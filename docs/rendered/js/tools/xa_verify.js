// [Alien pure view (js) | 874 fns, 0 structs | 34 effectful]
// effects: pmap=2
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

/** Hygienic Result short-circuiting binder: (cons t val) continues, (cons nil err) returns early. */
// macro
function xanLetOk(bnds, ...body) {
  if ((bnds === null)) {
    if ((tail(body) === null)) {
      return head(body);
    } else {
      return [sym("progn"), ...body];
    }
  } else {
    const b = head(bnds);
    return [sym("let"), [[sym("res#"), nth(1n, b)]], [sym("if"), [sym("null"), [sym("car"), sym("res#")]], sym("res#"), [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xan-let-ok"), tail(bnds), ...body]]]];
  }
}

/**
 * Discovered pure macro (via alien-fmt --discover-macros)
 * Construct a (cons nil msg) error Result by concatenating two string fragments.
 */
// macro
function xanErrCat(a, b) {
  return [sym("cons"), null, [sym("cat"), a, b]];
}

/** Type aliases for common native verifier container, result, and predicate shapes. */
/** @typedef {readonly string[]} XanStrList */

/** @typedef {readonly string[]} XanSymList */

/** @typedef {readonly bigint[]} XanIntList */

/** @typedef {ReadonlyMap<string, string>} XanStrMap */

/** @typedef {ReadonlyMap<string, boolean>} XanStrSet */

/** @typedef {ReadonlyMap<string, boolean>} XanSymSet */

/** @typedef {ReadonlyMap<bigint, boolean>} XanIntSet */

/** @typedef {ReadonlyMap<bigint, boolean>} XanIntUSet */

/** @typedef {ReadonlyMap<bigint, unknown>} XanIntAnyUMap */

/** @typedef {ReadonlyMap<bigint, bigint>} XanIntCntUMap */

/** @typedef {ReadonlyMap<unknown, unknown>} XanAnyUMap */

/** @typedef {[string, string]} XanStrPair */

/** @typedef {[boolean, unknown]} XanResPair */

/** @template A @typedef {[boolean, A]} XanRes */

/** @template A @typedef {((a0: A) => boolean)} XanPred */

/** Write text to stdout without duplicating a trailing newline. */
/** @param {string} s @caps !io */
function xanWriteStdout(s) {
  const n = al_len(s);
  if ((n === 0n)) {
    return null;
  } else if ((al_at(s, -1n) === 10n)) {
    return print(al_sub(s, 0n, al_wrap((n - 1n))));
  } else {
    return print(s);
  }
}

/** Write text to stderr, falling back to stdout if /dev/stderr is absent. */
/** @param {string} s @caps (!io !fs-ro) */
function xanWriteStderr(s) {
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
    return xanWriteStdout(s);
  }
}

/** Print a formatted alien-verify CLI error to stderr and return exit code 1. */
/** @param {string} msg @caps (!io !fs-ro) @returns {bigint} */
function xanErr(msg) {
  xanWriteStderr(("alien-verify: error: " + msg + "\n"));
  return 1n;
}

/** Tail-recursively prepend reversed list elements onto a tail without stack growth. */
/** @template A @param {readonly A[]} rxs @param {readonly A[]} tail_2 @returns {readonly A[]} */
function xanRevAppend(rxs, tail_2) {
  if ((rxs === null)) {
    return tail_2;
  } else {
    return xanRevAppend(tail(rxs), cons(head(rxs), tail_2));
  }
}

/** Concatenate two lists in O(n) via tail-recursive reverse-append. */
/** @template A @param {readonly A[]} xs @param {readonly A[]} ys @returns {readonly A[]} */
function xanAppendFast(xs, ys) {
  return xanRevAppend(reverse(xs), ys);
}

/** Tail-recursively verify that every element of a list satisfies a predicate function. */
/** @template A @param {XanPred<A>} pred @param {readonly A[]} xs @returns {boolean} */
function xanListAllP(pred, xs) {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(pred(head(xs)))) {
    return xanListAllP(pred, tail(xs));
  } else {
    return null;
  }
}

/** Tail-recursively check whether some element of a list satisfies a predicate function. */
/** @template A @param {XanPred<A>} pred @param {readonly A[]} xs @returns {boolean} */
function xanListAnyP(pred, xs) {
  if ((xs === null)) {
    return null;
  } else if (al_truthy(pred(head(xs)))) {
    return true;
  } else {
    return xanListAnyP(pred, tail(xs));
  }
}

/** Tail-recursively transform each list element through a pure function into a reversed accumulator. */
/** @template A, B @param {((a0: A) => B)} f @param {readonly A[]} xs @param {readonly B[]} acc @returns {readonly B[]} */
function xanListMapRev(f, xs, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xanListMapRev(f, tail(xs), cons(f(head(xs)), acc));
  }
}

/** Map a pure function over a list in linear time preserving element order. */
/** @template A, B @param {((a0: A) => B)} f @param {readonly A[]} xs @returns {readonly B[]} */
function xanListMap(f, xs) {
  return xanListMapRev(f, xs, null);
}

/** Tail-recursive proper-list length counter returning -1 on improper/dotted lists. */
/** @param {unknown} xs @param {bigint} acc @returns {bigint} */
function xanProperListLenLoop(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else if (pairp(xs)) {
    return xanProperListLenLoop(tail(xs), al_wrap((acc + 1n)));
  } else {
    return -1n;
  }
}

/** Return the length of a proper list, or -1 if improper/dotted. */
/** @param {unknown} xs @returns {bigint} */
function xanProperListLen(xs) {
  return xanProperListLenLoop(xs, 0n);
}

/** Return true if a value is a proper nil-terminated list. */
/** @param {unknown} xs @returns {boolean} */
function xanProperListP(xs) {
  return al_bool((xanProperListLen(xs) >= 0n));
}

/** Verify that every element of a proper list is a symbol. */
/** @param {unknown} xs @returns {boolean} */
function xanAllSymbolsP(xs) {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && symbolp(head(xs)))) {
    return xanAllSymbolsP(tail(xs));
  } else {
    return null;
  }
}

/** Validate the 5-element shape, non-boolean symbol name, and variable list of a law/verify-theorem form. */
function xanLawFormValidP(f) {
  return (
    (xanProperListLen(f) === 5n)
      ? (
        symbolp(head(tail(f)))
          ? (
            (!(head(tail(f)) === null))
              ? ((!(al_eq(head(tail(f)), true))) ? xanAllSymbolsP(nth(2n, f)) : null)
              : null
          )
          : null
      )
      : null
  );
}

/** Compute exact BigInt absolute value for GCD and linear-combination weights. */
function xanAbs(n) {
  if ((n < 0n)) {
    return (0n - n);
  } else {
    return n;
  }
}

/** Euclidean GCD loop over non-negative exact BigInts for Chvatal-Gomory cuts. */
function xanGcdLoop(a, b) {
  if ((b === 0n)) {
    return a;
  } else {
    return xanGcdLoop(b, al_mod(a, b));
  }
}

/** Compute the non-negative exact BigInt greatest common divisor of two integers. */
function xanGcd(a, b) {
  const aa = xanAbs(a);
  const bb = xanAbs(b);
  if ((aa === 0n)) {
    return bb;
  } else if ((bb === 0n)) {
    return aa;
  } else {
    return xanGcdLoop(aa, bb);
  }
}

/** Exact ceiling division for d > 0 using Alien's exact floor division / and mod */
function xanCeilDiv(a, d) {
  const q = al_div(a, d);
  const r = al_mod(a, d);
  if ((r === 0n)) {
    return q;
  } else {
    return (q + 1n);
  }
}

/** Return true if a filesystem path exists and is not a directory according to sys-stat. */
/** @param {string} path @caps !fs-ro @returns {boolean} */
function xanRegularFileP(path) {
  const st = sysStat(path);
  return (al_bool((!(st === null))) && al_bool((!(al_truthy(nth(3n, st))))));
}

/** Format a nanosecond duration as milliseconds with one decimal place. */
/** @returns {string} */
function xanFormatMs(dtNs) {
  const safeDt = ((dtNs < 0n) ? 0n : dtNs);
  const tenths = al_div((safeDt + 50000n), 100000n);
  const whole = al_div(tenths, 10n);
  const frac = al_mod(tenths, 10n);
  return (String(whole) + "." + String(frac));
}

/** Recognize a literal byte prefix without an interpreted per-byte loop. */
/** @param {string} s @param {string} pfx @returns {boolean} */
function xanStrStartsWithP(s, pfx) {
  return stringEqAt(s, 0n, pfx);
}

/** Return true if a literal byte substring is present. */
/** @param {string} hay @param {string} needle @returns {boolean} */
function xanStrContainsP(hay, needle) {
  return al_bool((stringFind(hay, needle, 0n) >= 0n));
}

/** Join fragments without allocating a second list for separators. */
/** @param {XanStrList} items @param {string} sep @returns {string} */
function xanJoin(items, sep) {
  return stringJoin(items, sep);
}

/** Escape quotes, backslashes, and control characters for --json diagnostic output. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {XanStrList} acc @returns {string} */
function xanJsonEscLoop(s, i, n, acc) {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const c = al_at(s, i);
    return xanJsonEscLoop(s, al_wrap((i + 1n)), n, cons(
      ((c === 34n) ? "\\\"" : ((c === 92n) ? "\\\\" : ((c === 10n) ? "\\n" : ((c === 13n) ? "\\r" : ((c === 9n) ? "\\t" : ((c < 32n) ? " " : stringRef(s, i))))))),
      acc
    ));
  }
}

/** Format a string as a JSON-escaped double-quoted string literal. */
/** @param {string} s @returns {string} */
function xanJsonStr(s) {
  return ("\"" + xanJsonEscLoop(s, 0n, al_len(s), null) + "\"");
}

/** Convert vector elements from high to low index into a list. */
/** @template A @param {readonly A[]} v @param {bigint} i @param {readonly A[]} acc @returns {readonly A[]} */
function xanVecToListLoop(v, i, acc) {
  if ((i < 0n)) {
    return acc;
  } else {
    return xanVecToListLoop(v, al_wrap((i - 1n)), cons(al_at(v, i), acc));
  }
}

/** Convert a vector literal into a list for AST scanning. */
/** @template A @param {readonly A[]} v @returns {readonly A[]} */
function xanVecToList(v) {
  return xanVecToListLoop(v, al_wrap((al_len(v) - 1n)), null);
}

/** Runtime exact domain bounds (matching compiled Alien runtime & xa_lean) */
function xanFxMin() {
  return (0n - 1152921504606846976n);
}

/** Return Alien's maximum signed 61-bit tagged fixnum (2^60 - 1). */
function xanFxMax() {
  return 1152921504606846975n;
}

/** Return the minimum signed 64-bit integer (-2^63) for raw struct fields and packed i64 lanes. */
function xanI64RawMin() {
  return (0n - 9223372036854775808n);
}

/** Return the maximum signed 64-bit integer (2^63 - 1) for raw struct fields and packed i64 lanes. */
function xanI64RawMax() {
  return 9223372036854775807n;
}

/** Return the maximum sound runtime container length bound (2^47). */
function xanVlenMax() {
  return 140737488355328n;
}

/** Return the minimum signed 32-bit element value (-2^31) for i32-vec bounds. */
function xanI32Min() {
  return (0n - 2147483648n);
}

/** Return the maximum signed 32-bit element value (2^31 - 1) for i32-vec bounds. */
function xanI32Max() {
  return 2147483647n;
}

/** Return the runtime maximum element count cap for i64-vec and f64-vec allocations. */
function xanI64vecCap() {
  return 33554432n;
}

/** Return the runtime maximum element count cap for i32-vec allocations. */
function xanI32vecCap() {
  return 134217724n;
}

/** Return the runtime maximum element count cap for f32-vec allocations. */
function xanF32vecCap() {
  return 134217724n;
}

/** Return the runtime maximum element count cap for u8-vec allocations. */
function xanU8vecCap() {
  return 268435456n;
}

/** Return the largest length accepted in a length-indexed vector type such as (i64-vec N) or (vec T N). */
function xanTylenMax() {
  return 1048576n;
}

/**
 * Source reader.  The verifier MUST read a program exactly as the compiler does, so it uses pure `try-parse-lisp` (the
 * compiler's own reader: `|...|` escaped symbols, string escapes, `#(..)`, quote/quasiquote chains, bare-`.` dotted tails, f64 literals,
 * ASCII case folding of symbols) instead of a private re-implementation.  The earlier private tokenizer did not know `|...|`
 * (so `|a b|`, `|;|` or `|"|` desynchronised it from the compiler, and a program could be verified against a different
 * AST than the one compiled) and read `1.5` as a symbol.  f64 values have no faithful model in the integer/Lean encoding, so a
 * float literal anywhere in the source (code or quoted data) is rejected rather than modelled (`|1.5|` is a symbol, not a
 * float literal, and is accepted).
 */
/** @param {readonly unknown[]} stk @returns {boolean} */
function xanHasF64P(stk) {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    const rest = tail(stk);
    if (f64p(x)) {
      return true;
    } else if (pairp(x)) {
      return xanHasF64P(cons(head(x), cons(tail(x), rest)));
    } else if (vecp(x)) {
      return xanHasF64P(xanRevAppend(reverse(xanVecToList(x)), rest));
    } else {
      return xanHasF64P(rest);
    }
  }
}

/** Parses Alien source with pure `try-parse-lisp` without `!try`, reporting syntax and f64-literal errors as `(nil . msg)`. */
/** @param {string} src @returns {XanResPair} */
function xanParseLisp(src) {
  const r = tryParseLisp(src);
  if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
    return cons(null, ("parse error: " + String(al_at(r, 1n))));
  } else if (al_truthy(xanHasF64P([al_at(r, 1n)]))) {
    return cons(
      null,
      "float literal is not modelled by the native verifier (f64 values are unmodelled; verification fails closed)"
    );
  } else {
    return cons(true, al_at(r, 1n));
  }
}

/** Recognize mutable/linear container base types that permit a leading '!' uniqueness sigil. */
function xanBangBaseP(s) {
  return (
    al_equal(s, "vec") ||
    (
      al_equal(s, "map") ||
      (
        al_equal(s, "i64-vec") ||
        (
          al_equal(s, "f64-vec") ||
          (al_equal(s, "f32-vec") || (al_equal(s, "i32-vec") || al_equal(s, "u8-vec")))
        )
      )
    )
  );
}

/** Recognize a packed vector base name that may carry a length index, as in (i64-vec N). */
function xanPackedVecBaseP(s) {
  return (
    al_equal(s, "i64-vec") ||
    (
      al_equal(s, "i32-vec") ||
      (al_equal(s, "u8-vec") || (al_equal(s, "f32-vec") || al_equal(s, "f64-vec")))
    )
  );
}

/** Validate the N of a length-indexed vector type: an exact non-negative integer no larger than the type-length cap. */
function xanTylenLitP(x) {
  return (numberp(x) && (al_bool((!f64p(x))) && (al_bool((x >= 0n)) && al_bool((x <= xanTylenMax())))));
}

/**
 * Map a length-indexed vector base name to the length builtin whose invariant is assumed, or nil to stay fail-closed
 * (f32-vec and f64-vec carry no modelled length fact, matching the verifier's refusal to model float lanes).
 */
function xanTylenLenOp(s) {
  if (al_equal(s, "i64-vec")) {
    return sym("i64-vec-len");
  } else if (al_equal(s, "i32-vec")) {
    return sym("i32-vec-len");
  } else if (al_equal(s, "u8-vec")) {
    return sym("u8-vec-len");
  } else if ((al_equal(s, "vec") || al_equal(s, "vector"))) {
    return sym("vec-len");
  } else {
    return null;
  }
}

/** Strip a valid leading '!' uniqueness prefix from a container type name and lowercase it. */
function xanUnbangTypeStr(sym_2) {
  const s = stringDowncase((symbolp(sym_2) ? String(sym_2) : sym_2));
  if (((al_len(s) > 1n) && (al_at(s, 0n) === 33n))) {
    const base = al_sub(s, 1n, al_len(s));
    if (al_truthy(xanBangBaseP(base))) {
      return base;
    } else {
      return s;
    }
  } else {
    return s;
  }
}

/** Recognize reserved built-in type and keyword names forbidden as type parameter or alias names. */
function xanBuiltinTypeNameP(s) {
  return (
    al_equal(s, "any") ||
    (
      al_equal(s, "val") ||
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
                                                              al_equal(s, "fn") ||
                                                              (
                                                                al_equal(s, "function") ||
                                                                (
                                                                  al_equal(s, "?") ||
                                                                  (
                                                                    al_equal(s, "or") ||
                                                                    (
                                                                      al_equal(s, "&rest") ||
                                                                      (
                                                                        al_equal(s, "tuple") ||
                                                                        (
                                                                          al_equal(s, "future") ||
                                                                          (
                                                                            al_equal(s, "values") ||
                                                                            (
                                                                              al_equal(s, "struct") ||
                                                                              (
                                                                                al_equal(s, "defstruct") ||
                                                                                (
                                                                                  al_equal(s, "data") ||
                                                                                  (
                                                                                    al_equal(s, "type") ||
                                                                                    (
                                                                                      al_equal(s, "module") ||
                                                                                      (al_equal(s, "import") || (al_equal(s, "export") || al_equal(s, "__xan_nom")))
                                                                                    )
                                                                                  )
                                                                                )
                                                                              )
                                                                            )
                                                                          )
                                                                        )
                                                                      )
                                                                    )
                                                                  )
                                                                )
                                                              )
                                                            )
                                                          )
                                                        )
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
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

/** Check whether a symbol names a built-in Alien primitive or container type. */
function xanKnownPrimTypeP(sym_2) {
  if ((!symbolp(sym_2))) {
    return null;
  } else {
    const s = xanUnbangTypeStr(sym_2);
    return (
      al_equal(s, "i64") ||
      (
        al_equal(s, "int") ||
        (
          al_equal(s, "fixnum") ||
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
                                                  al_equal(s, "any") ||
                                                  (
                                                    al_equal(s, "val") ||
                                                    (
                                                      al_equal(s, "list") ||
                                                      (
                                                        al_equal(s, "pair") ||
                                                        (al_equal(s, "fn") || (al_equal(s, "function") || al_equal(s, "future")))
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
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

/** Return true if a token is the '->' return-type separator symbol. */
function xanArrowSymP(x) {
  return (symbolp(x) && al_equal(String(x), "->"));
}

/** Return true if a symbol begins with '!' (capability annotation or uniqueness sigil). */
function xanSymBangP(x) {
  return (
    symbolp(x)
      ? (() => {
        const s = String(x);
        return (al_bool((al_len(s) > 0n)) && al_bool((al_at(s, 0n) === 33n)));
      })()
      : null
  );
}

/** Validate a lowercased capability name against Alien's static capability set. */
function xanCapNameValidP(low) {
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
                (
                  al_equal(low, "jit") ||
                  (al_equal(low, "try") || (al_equal(low, "dyn") || al_equal(low, "ffi")))
                )
              )
            )
          )
        )
      )
    )
  );
}

/** Recognize an effect variable (!e): '!' followed by a non-builtin-cap, non-pure, non-unique-base name. */
function xanEffVarP(x) {
  return (
    symbolp(x)
      ? (
        (!(x === null))
          ? (
            (!(al_eq(x, true)))
              ? (() => {
                const raw = String(x);
                return (
                  (al_len(raw) > 1n)
                    ? (
                      (al_at(raw, 0n) === 33n)
                        ? (
                          (!al_truthy(xanHasSlashP(raw)))
                            ? (() => {
                              const low = stringDowncase(al_sub(raw, 1n, al_len(raw)));
                              return (
                                al_bool((!(al_equal(low, "pure")))) &&
                                (al_bool((!al_truthy(xanCapNameValidP(low)))) && al_bool((!al_truthy(xanBangBaseP(low)))))
                              );
                            })()
                            : null
                        )
                        : null
                    )
                    : null
                );
              })()
              : null
          )
          : null
      )
      : null
  );
}

/** Detect whether a header token is a capability annotation (!cap or (!cap ...)). */
function xanCapFormP(c0) {
  return al_or(xanSymBangP(c0), () => (pairp(c0) ? xanSymBangP(head(c0)) : null));
}

/** Parse a single capability symbol or in-scope effect variable, rejecting removed !pure and undeclared effects. */
function xanParseOneCap(sym_2, epSet) {
  if ((!symbolp(sym_2))) {
    return xanErrCat("Unknown capability annotation: ", String(sym_2));
  } else {
    const raw = String(sym_2);
    if (((al_len(raw) < 2n) || (!(al_at(raw, 0n) === 33n)))) {
      return xanErrCat("Unknown capability annotation: ", raw);
    } else {
      const low = stringDowncase(al_sub(raw, 1n, al_len(raw)));
      if (al_equal(low, "pure")) {
        return cons(null, "Capability error: functions are pure by default; !pure is removed");
      } else if (al_truthy(xanCapNameValidP(low))) {
        return cons(true, low);
      } else if ((al_truthy(xanEffVarP(sym_2)) && (!(epSet === null)) && epSet.has(sym_2))) {
        return cons(true, stringDowncase(raw));
      } else {
        return xanErrCat("Unknown capability annotation: ", raw);
      }
    }
  }
}

/** Validate and format a parenthesized list of capability annotations and in-scope effect variables. */
function xanParseCapListLoop(xs, hasother, acc, epSet) {
  if ((xs === null)) {
    if ((hasother === null)) {
      return cons(null, "Unknown capability annotation: empty capability list");
    } else {
      return cons(true, [sym("effect"), null, bytesConcat(reverse(cons(")", acc)))]);
    }
  } else if ((!pairp(xs))) {
    return cons(null, "Unknown capability annotation: invalid capability list");
  } else {
    return xanLetOk((pr(xanParseOneCap(head(xs), epSet)))(), (() => {
      const sep = ((tail(acc) === null) ? "" : " ");
      const nacc = cons(String(head(xs)), cons(sep, acc));
      return xanParseCapListLoop(tail(xs), true, nacc, epSet);
    })());
  }
}

/** Parse a function header capability clause into (vec cap-mode cap-err cap-spec). */
function xanParseFnCapSpec(c0, epSet) {
  if (symbolp(c0)) {
    const pr = xanParseOneCap(c0, epSet);
    if ((head(pr) === null)) {
      return [sym("effect"), tail(pr), String(c0)];
    } else {
      return [sym("effect"), null, String(c0)];
    }
  } else if ((pairp(c0) && al_truthy(xanProperListP(c0)))) {
    const res = xanParseCapListLoop(c0, null, ["("], epSet);
    if ((head(res) === null)) {
      return [sym("effect"), tail(res), ""];
    } else {
      return tail(res);
    }
  } else {
    return [sym("effect"), "Unknown capability annotation: invalid capability spec", ""];
  }
}

/** Validate every item in a non-empty (fn (...) R (!c1 !e ...)) effect list (rejecting !pure and undeclared !e). */
function xanValidFnEffListP(xs, epSet) {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    return null;
  } else {
    const c = head(xs);
    if ((!symbolp(c))) {
      return null;
    } else {
      const raw = String(c);
      if (((al_len(raw) < 2n) || (!(al_at(raw, 0n) === 33n)))) {
        return null;
      } else {
        const low = stringDowncase(al_sub(raw, 1n, al_len(raw)));
        if ((al_truthy(xanCapNameValidP(low)) ||
          (al_truthy(xanEffVarP(c)) && (!(epSet === null)) && epSet.has(c)))) {
          return xanValidFnEffListP(tail(xs), epSet);
        } else {
          return null;
        }
      }
    }
  }
}

/** Validate the 3rd effect argument of (fn (A ...) R eff): (), !pure, !cap/!e, or (!c1 !e ...). */
function xanValidFnEffP(eff, epSet) {
  if ((eff === null)) {
    return true;
  } else if (symbolp(eff)) {
    const raw = String(eff);
    if (((al_len(raw) < 2n) || (!(al_at(raw, 0n) === 33n)))) {
      return null;
    } else {
      const low = stringDowncase(al_sub(raw, 1n, al_len(raw)));
      return (
        al_equal(low, "pure")
          ? true
          : al_or(
            xanCapNameValidP(low),
            () => (al_truthy(xanEffVarP(eff)) ? (al_bool((!(epSet === null))) && al_bool(epSet.has(eff))) : null)
          )
      );
    }
  } else if ((pairp(eff) && al_truthy(xanProperListP(eff)))) {
    return xanValidFnEffListP(eff, epSet);
  } else {
    return null;
  }
}

/** Compare two strings lexicographically by byte value for deterministic effect-set canonicalization. */
function xanStrLtLoop(a, b, i, na, nb) {
  if (((i >= na) && (i >= nb))) {
    return null;
  } else if ((i >= na)) {
    return true;
  } else if ((i >= nb)) {
    return null;
  } else if ((al_at(a, i) < al_at(b, i))) {
    return true;
  } else if ((al_at(a, i) > al_at(b, i))) {
    return null;
  } else {
    return xanStrLtLoop(a, b, al_wrap((i + 1n)), na, nb);
  }
}

/** Insert a lowercased effect name into a strictly sorted deduplicated list. */
function xanInsertStrSorted(s, xs) {
  if ((xs === null)) {
    return [s];
  } else if (al_equal(s, head(xs))) {
    return xs;
  } else if (al_truthy(xanStrLtLoop(s, head(xs), 0n, al_len(s), al_len(head(xs))))) {
    return cons(s, xs);
  } else {
    return cons(head(xs), xanInsertStrSorted(s, tail(xs)));
  }
}

/** Fold a list of validated effect tokens into a sorted deduplicated list of lowercased effect names. */
function xanNormFnEffList(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return xanNormFnEffList(tail(xs), xanInsertStrSorted(stringDowncase(String(head(xs))), acc));
  }
}

/** Normalize a validated (fn ...) effect annotation to nil (pure) or a canonical sorted effect-name list. */
function xanNormFnEff(eff) {
  if ((eff === null)) {
    return null;
  } else if (symbolp(eff)) {
    const s = stringDowncase(String(eff));
    if (al_equal(s, "!pure")) {
      return null;
    } else {
      return [s];
    }
  } else if (pairp(eff)) {
    return xanNormFnEffList(eff, null);
  } else {
    return null;
  }
}

/** Recognize the ':when' guard keyword inside match clauses. */
function xanWhenKwP(x) {
  return (symbolp(x) && al_equal(stringDowncase(String(x)), ":when"));
}

/** Decompose a match clause into validity flag, pattern, optional :when guard, and body expressions. */
function xanSplitMatchClause(cl) {
  if (((!pairp(cl)) || (!al_truthy(xanProperListP(cl))))) {
    return [null, null, null, null, null];
  } else {
    const pat = head(cl);
    const rest = tail(cl);
    if ((pairp(rest) && al_truthy(xanWhenKwP(head(rest))))) {
      if ((pairp(tail(rest)) && pairp(tail(tail(rest))))) {
        return [true, pat, true, nth(1n, rest), tail(tail(rest))];
      } else {
        return [null, null, null, null, null];
      }
    } else if ((rest === null)) {
      return [null, null, null, null, null];
    } else {
      return [true, pat, null, true, rest];
    }
  }
}

/** Recognize all Alien special forms and top-level keywords that cannot be redefined or used as bare values. */
function xanSpecialHeadP(op) {
  switch (op) {
    case sym("quote"):
    {
      return true;
    }
    case sym("__xa_vec_lit"):
    {
      return true;
    }
    case sym("__xan_float"):
    {
      return true;
    }
    case sym("if"):
    {
      return true;
    }
    case sym("let"):
    {
      return true;
    }
    case sym("par-let"):
    {
      return true;
    }
    case sym("let*"):
    {
      return true;
    }
    case sym("mv-let"):
    {
      return true;
    }
    case sym("bind"):
    {
      return true;
    }
    case sym("values"):
    {
      return true;
    }
    case sym("progn"):
    {
      return true;
    }
    case sym("with-arena"):
    {
      return true;
    }
    case sym("and"):
    {
      return true;
    }
    case sym("or"):
    {
      return true;
    }
    case sym("cond"):
    {
      return true;
    }
    case sym("case"):
    {
      return true;
    }
    case sym("match"):
    {
      return true;
    }
    case sym("lambda"):
    {
      return true;
    }
    case sym("->>"):
    {
      return true;
    }
    case sym("def"):
    {
      return true;
    }
    case sym("defun"):
    {
      return true;
    }
    case sym("def-"):
    {
      return true;
    }
    case sym("defun-local"):
    {
      return true;
    }
    case sym("struct"):
    {
      return true;
    }
    case sym("defstruct"):
    {
      return true;
    }
    case sym("data"):
    {
      return true;
    }
    case sym("law"):
    {
      return true;
    }
    case sym("bidi-law"):
    {
      return true;
    }
    case sym("verify-theorem"):
    {
      return true;
    }
    case sym("module"):
    {
      return true;
    }
    case sym("import"):
    {
      return true;
    }
    case sym("export"):
    {
      return true;
    }
    case sym("extern-c"):
    {
      return true;
    }
    case sym("export-c"):
    {
      return true;
    }
    case sym("requires"):
    {
      return true;
    }
    case sym("ensures"):
    {
      return true;
    }
    case sym("decreases"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Recognize all top-level and module-level function definition heads. */
function xanDefHeadP(hd) {
  return (
    al_eq(hd, sym("def")) ||
    (al_eq(hd, sym("defun")) || (al_eq(hd, sym("def-")) || al_eq(hd, sym("defun-local"))))
  );
}

/** Recognize pure special forms permitted inside verified pure expressions. */
function xanPureSpecialP(op) {
  switch (op) {
    case sym("quote"):
    {
      return true;
    }
    case sym("__xa_vec_lit"):
    {
      return true;
    }
    case sym("__xan_float"):
    {
      return true;
    }
    case sym("if"):
    {
      return true;
    }
    case sym("let"):
    {
      return true;
    }
    case sym("par-let"):
    {
      return true;
    }
    case sym("let*"):
    {
      return true;
    }
    case sym("mv-let"):
    {
      return true;
    }
    case sym("bind"):
    {
      return true;
    }
    case sym("values"):
    {
      return true;
    }
    case sym("progn"):
    {
      return true;
    }
    case sym("with-arena"):
    {
      return true;
    }
    case sym("and"):
    {
      return true;
    }
    case sym("or"):
    {
      return true;
    }
    case sym("cond"):
    {
      return true;
    }
    case sym("case"):
    {
      return true;
    }
    case sym("match"):
    {
      return true;
    }
    case sym("lambda"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Identify effectful, mutating, concurrency, dynamic-dispatch, and unmodeled float-reduction ops forbidden in pure code. */
function xanImpureOpP(sym_2) {
  if ((!symbolp(sym_2))) {
    return null;
  } else {
    const raw = stringDowncase(String(sym_2));
    const s = (
      ((al_len(raw) > 7n) && al_equal(al_sub(raw, 0n, 7n), "__xa_b_"))
        ? al_sub(raw, 7n, al_len(raw))
        : raw
    );
    return (
      al_equal(s, "defvar") ||
      (
        al_equal(s, "setq") ||
        (
          al_equal(s, "while") ||
          (
            al_equal(s, "print") ||
            (
              al_equal(s, "print-err") ||
              (
                al_equal(s, "write-stdout") ||
                (
                  al_equal(s, "read-file") ||
                  (
                    al_equal(s, "write-file") ||
                    (
                      al_equal(s, "append-file") ||
                      (
                        al_equal(s, "bytes-write-file") ||
                        (
                          al_equal(s, "bytes-patch-u32") ||
                          (
                            al_equal(s, "read-line") ||
                            (
                              al_equal(s, "mmap-file") ||
                              (
                                al_equal(s, "cli-args") ||
                                (
                                  al_equal(s, "spawn") ||
                                  (
                                    al_equal(s, "pmap") ||
                                    (
                                      al_equal(s, "pmap-vec") ||
                                      (
                                        al_equal(s, "pfold") ||
                                        (
                                          al_equal(s, "par-run") ||
                                          (
                                            al_equal(s, "future") ||
                                            (
                                              al_equal(s, "force") ||
                                              (
                                                al_equal(s, "futurep") ||
                                                (
                                                  al_equal(s, "spawn-future") ||
                                                  (
                                                    al_equal(s, "await") ||
                                                    (
                                                      al_equal(s, "self") ||
                                                      (
                                                        al_equal(s, "send") ||
                                                        (
                                                          al_equal(s, "recv") ||
                                                          (
                                                            al_equal(s, "recv-timeout") ||
                                                            (
                                                              al_equal(s, "recv-match") ||
                                                              (
                                                                al_equal(s, "monitor") ||
                                                                (
                                                                  al_equal(s, "demonitor") ||
                                                                  (
                                                                    al_equal(s, "make-pid") ||
                                                                    (
                                                                      al_equal(s, "spawn-link") ||
                                                                      (
                                                                        al_equal(s, "spawn-monitor") ||
                                                                        (
                                                                          al_equal(s, "trap-exit") ||
                                                                          (
                                                                            al_equal(s, "__xa_recv_stash_take") ||
                                                                            (
                                                                              al_equal(s, "__xa_recv_stash_put") ||
                                                                              (
                                                                                al_equal(s, "__xa_recv_deadline") ||
                                                                                (
                                                                                  al_equal(s, "__xa_recv_mbox_raw") ||
                                                                                  (
                                                                                    al_equal(s, "xa-write-elf-raw") ||
                                                                                    (
                                                                                      al_equal(s, "xa-try") ||
                                                                                      (
                                                                                        al_equal(s, "error") ||
                                                                                        (
                                                                                          al_equal(s, "return-val") ||
                                                                                          (
                                                                                            al_equal(s, "catch-return") ||
                                                                                            (
                                                                                              al_equal(s, "apply") ||
                                                                                              (
                                                                                                al_equal(s, "funcall") ||
                                                                                                (
                                                                                                  al_equal(s, "sys-argv") ||
                                                                                                  (
                                                                                                    al_equal(s, "sys-stat") ||
                                                                                                    (
                                                                                                      al_equal(s, "sys-lstat") ||
                                                                                                      (
                                                                                                        al_equal(s, "sys-readlink") ||
                                                                                                        (
                                                                                                          al_equal(s, "sys-getcwd") ||
                                                                                                          (
                                                                                                            al_equal(s, "sys-mkdir") ||
                                                                                                            (
                                                                                                              al_equal(s, "sys-rename") ||
                                                                                                              (
                                                                                                                al_equal(s, "sys-unlink") ||
                                                                                                                (
                                                                                                                  al_equal(s, "sys-time-ns") ||
                                                                                                                  (
                                                                                                                    al_equal(s, "sys-readdir") ||
                                                                                                                    (
                                                                                                                      al_equal(s, "sys-exec") ||
                                                                                                                      (
                                                                                                                        al_equal(s, "proc-spawn") ||
                                                                                                                        (
                                                                                                                          al_equal(s, "proc-write") ||
                                                                                                                          (
                                                                                                                            al_equal(s, "proc-read-line") ||
                                                                                                                            (
                                                                                                                              al_equal(s, "proc-wait") ||
                                                                                                                              (
                                                                                                                                al_equal(s, "unix-listen") ||
                                                                                                                                (
                                                                                                                                  al_equal(s, "unix-accept") ||
                                                                                                                                  (
                                                                                                                                    al_equal(s, "unix-connect") ||
                                                                                                                                    (
                                                                                                                                      al_equal(s, "unix-read-line") ||
                                                                                                                                      (
                                                                                                                                        al_equal(s, "unix-read-line-bounded") ||
                                                                                                                                        (
                                                                                                                                          al_equal(s, "unix-write") ||
                                                                                                                                          (
                                                                                                                                            al_equal(s, "unix-write-bounded") ||
                                                                                                                                            (
                                                                                                                                              al_equal(s, "unix-close") ||
                                                                                                                                              (
                                                                                                                                                al_equal(s, "node-listen") ||
                                                                                                                                                (
                                                                                                                                                  al_equal(s, "node-connect") ||
                                                                                                                                                  (
                                                                                                                                                    al_equal(s, "xa-jit-call") ||
                                                                                                                                                    (
                                                                                                                                                      al_equal(s, "xa-jit-sandbox") ||
                                                                                                                                                      (
                                                                                                                                                        al_equal(s, "xa-jit-sandbox-stats") ||
                                                                                                                                                        (
                                                                                                                                                          al_equal(s, "xa-jit-sandbox-isolated") ||
                                                                                                                                                          (
                                                                                                                                                            al_equal(s, "f64-vec-make") ||
                                                                                                                                                            (
                                                                                                                                                              al_equal(s, "f64-vec-from-list") ||
                                                                                                                                                              (
                                                                                                                                                                al_equal(s, "f64-vec-len") ||
                                                                                                                                                                (
                                                                                                                                                                  al_equal(s, "f64-vec-ref") ||
                                                                                                                                                                  (
                                                                                                                                                                    al_equal(s, "f64-vec-set") ||
                                                                                                                                                                    (
                                                                                                                                                                      al_equal(s, "f64-vec-add") ||
                                                                                                                                                                      (
                                                                                                                                                                        al_equal(s, "f64-vec-mul") ||
                                                                                                                                                                        (
                                                                                                                                                                          al_equal(s, "f64-vec-scale") ||
                                                                                                                                                                          (
                                                                                                                                                                            al_equal(s, "f64-vec-axpy") ||
                                                                                                                                                                            (
                                                                                                                                                                              al_equal(s, "f64-vec-dot") ||
                                                                                                                                                                              (
                                                                                                                                                                                al_equal(s, "f64-vec-sum") ||
                                                                                                                                                                                (
                                                                                                                                                                                  al_equal(s, "f32-vec-dot") ||
                                                                                                                                                                                  (
                                                                                                                                                                                    al_equal(s, "f32-vec-sum") ||
                                                                                                                                                                                    (
                                                                                                                                                                                      al_equal(s, "ffi-ptr-add") ||
                                                                                                                                                                                      (
                                                                                                                                                                                        al_equal(s, "ffi-read-bytes") ||
                                                                                                                                                                                        (
                                                                                                                                                                                          al_equal(s, "ffi-write-bytes") ||
                                                                                                                                                                                          (
                                                                                                                                                                                            al_equal(s, "ffi-read-str") ||
                                                                                                                                                                                            (
                                                                                                                                                                                              al_equal(s, "ffi-read-cstr") ||
                                                                                                                                                                                              (
                                                                                                                                                                                                al_equal(s, "ffi-read-i64") ||
                                                                                                                                                                                                (al_equal(s, "ffi-write-i64") || (al_equal(s, "ffi-read-f64") || al_equal(s, "ffi-write-f64")))
                                                                                                                                                                                              )
                                                                                                                                                                                            )
                                                                                                                                                                                          )
                                                                                                                                                                                        )
                                                                                                                                                                                      )
                                                                                                                                                                                    )
                                                                                                                                                                                  )
                                                                                                                                                                                )
                                                                                                                                                                              )
                                                                                                                                                                            )
                                                                                                                                                                          )
                                                                                                                                                                        )
                                                                                                                                                                      )
                                                                                                                                                                    )
                                                                                                                                                                  )
                                                                                                                                                                )
                                                                                                                                                              )
                                                                                                                                                            )
                                                                                                                                                          )
                                                                                                                                                        )
                                                                                                                                                      )
                                                                                                                                                    )
                                                                                                                                                  )
                                                                                                                                                )
                                                                                                                                              )
                                                                                                                                            )
                                                                                                                                          )
                                                                                                                                        )
                                                                                                                                      )
                                                                                                                                    )
                                                                                                                                  )
                                                                                                                                )
                                                                                                                              )
                                                                                                                            )
                                                                                                                          )
                                                                                                                        )
                                                                                                                      )
                                                                                                                    )
                                                                                                                  )
                                                                                                                )
                                                                                                              )
                                                                                                            )
                                                                                                          )
                                                                                                        )
                                                                                                      )
                                                                                                    )
                                                                                                  )
                                                                                                )
                                                                                              )
                                                                                            )
                                                                                          )
                                                                                        )
                                                                                      )
                                                                                    )
                                                                                  )
                                                                                )
                                                                              )
                                                                            )
                                                                          )
                                                                        )
                                                                      )
                                                                    )
                                                                  )
                                                                )
                                                              )
                                                            )
                                                          )
                                                        )
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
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

/** Allowlist of pure built-in functions permitted during the static purity audit. */
function xanPureBuiltinP(op) {
  switch (op) {
    case sym("+"):
    {
      return true;
    }
    case sym("-"):
    {
      return true;
    }
    case sym("*"):
    {
      return true;
    }
    case sym("/"):
    {
      return true;
    }
    case sym("mod"):
    {
      return true;
    }
    case sym("fx+"):
    {
      return true;
    }
    case sym("fx-"):
    {
      return true;
    }
    case sym("fx*"):
    {
      return true;
    }
    case sym("fx/"):
    {
      return true;
    }
    case sym("fxmod"):
    {
      return true;
    }
    case sym("fxand"):
    {
      return true;
    }
    case sym("fxor"):
    {
      return true;
    }
    case sym("fxxor"):
    {
      return true;
    }
    case sym("fxshl"):
    {
      return true;
    }
    case sym("fxshr"):
    {
      return true;
    }
    case sym("<"):
    {
      return true;
    }
    case sym(">"):
    {
      return true;
    }
    case sym("<="):
    {
      return true;
    }
    case sym(">="):
    {
      return true;
    }
    case sym("="):
    {
      return true;
    }
    case sym("fx<"):
    {
      return true;
    }
    case sym("fx>"):
    {
      return true;
    }
    case sym("fx<="):
    {
      return true;
    }
    case sym("fx>="):
    {
      return true;
    }
    case sym("fx="):
    {
      return true;
    }
    case sym("eq"):
    {
      return true;
    }
    case sym("equal"):
    {
      return true;
    }
    case sym("cons"):
    {
      return true;
    }
    case sym("car"):
    {
      return true;
    }
    case sym("cdr"):
    {
      return true;
    }
    case sym("cadr"):
    {
      return true;
    }
    case sym("cddr"):
    {
      return true;
    }
    case sym("caar"):
    {
      return true;
    }
    case sym("cdar"):
    {
      return true;
    }
    case sym("list"):
    {
      return true;
    }
    case sym("append"):
    {
      return true;
    }
    case sym("reverse"):
    {
      return true;
    }
    case sym("length"):
    {
      return true;
    }
    case sym("nth"):
    {
      return true;
    }
    case sym("assoc"):
    {
      return true;
    }
    case sym("member"):
    {
      return true;
    }
    case sym("null"):
    {
      return true;
    }
    case sym("not"):
    {
      return true;
    }
    case sym("pairp"):
    {
      return true;
    }
    case sym("numberp"):
    {
      return true;
    }
    case sym("symbolp"):
    {
      return true;
    }
    case sym("stringp"):
    {
      return true;
    }
    case sym("vecp"):
    {
      return true;
    }
    case sym("pvecp"):
    {
      return true;
    }
    case sym("mapp"):
    {
      return true;
    }
    case sym("pidp"):
    {
      return true;
    }
    case sym("f64p"):
    {
      return true;
    }
    case sym("slicep"):
    {
      return true;
    }
    case sym("functionp"):
    {
      return true;
    }
    case sym("i64-vecp"):
    {
      return true;
    }
    case sym("f64-vecp"):
    {
      return true;
    }
    case sym("f32-vecp"):
    {
      return true;
    }
    case sym("i32-vecp"):
    {
      return true;
    }
    case sym("u8-vecp"):
    {
      return true;
    }
    case sym("vec"):
    {
      return true;
    }
    case sym("vec-ref"):
    {
      return true;
    }
    case sym("vec-set"):
    {
      return true;
    }
    case sym("vec-len"):
    {
      return true;
    }
    case sym("vec-get-or"):
    {
      return true;
    }
    case sym("pvec-empty"):
    {
      return true;
    }
    case sym("pvec-len"):
    {
      return true;
    }
    case sym("pvec-ref"):
    {
      return true;
    }
    case sym("pvec-set"):
    {
      return true;
    }
    case sym("pvec-push"):
    {
      return true;
    }
    case sym("pvec-get-or"):
    {
      return true;
    }
    case sym("list-head-or"):
    {
      return true;
    }
    case sym("try-parse-lisp"):
    {
      return true;
    }
    case sym("i64-vec-make"):
    {
      return true;
    }
    case sym("i64-vec-from-list"):
    {
      return true;
    }
    case sym("i64-vec-len"):
    {
      return true;
    }
    case sym("i64-vec-ref"):
    {
      return true;
    }
    case sym("i64-vec-set"):
    {
      return true;
    }
    case sym("i64-vec-sum"):
    {
      return true;
    }
    case sym("f32-vec-make"):
    {
      return true;
    }
    case sym("f32-vec-from-list"):
    {
      return true;
    }
    case sym("f32-vec-len"):
    {
      return true;
    }
    case sym("f32-vec-ref"):
    {
      return true;
    }
    case sym("f32-vec-set"):
    {
      return true;
    }
    case sym("f32-vec-add"):
    {
      return true;
    }
    case sym("f32-vec-scale"):
    {
      return true;
    }
    case sym("i32-vec-make"):
    {
      return true;
    }
    case sym("i32-vec-from-list"):
    {
      return true;
    }
    case sym("i32-vec-len"):
    {
      return true;
    }
    case sym("i32-vec-ref"):
    {
      return true;
    }
    case sym("i32-vec-set"):
    {
      return true;
    }
    case sym("i32-vec-add"):
    {
      return true;
    }
    case sym("i32-vec-dot"):
    {
      return true;
    }
    case sym("i32-vec-sum"):
    {
      return true;
    }
    case sym("u8-vec-make"):
    {
      return true;
    }
    case sym("u8-vec-from-list"):
    {
      return true;
    }
    case sym("u8-vec-len"):
    {
      return true;
    }
    case sym("u8-vec-ref"):
    {
      return true;
    }
    case sym("u8-vec-set"):
    {
      return true;
    }
    case sym("u8-vec-find"):
    {
      return true;
    }
    case sym("u8-vec-sum"):
    {
      return true;
    }
    case sym("make-map"):
    {
      return true;
    }
    case sym("map"):
    {
      return true;
    }
    case sym("map-get"):
    {
      return true;
    }
    case sym("map-get-or"):
    {
      return true;
    }
    case sym("map-put"):
    {
      return true;
    }
    case sym("map-has"):
    {
      return true;
    }
    case sym("map-del"):
    {
      return true;
    }
    case sym("map-len"):
    {
      return true;
    }
    case sym("get"):
    {
      return true;
    }
    case sym("get-or"):
    {
      return true;
    }
    case sym("put"):
    {
      return true;
    }
    case sym("has"):
    {
      return true;
    }
    case sym("del"):
    {
      return true;
    }
    case sym("string-length"):
    {
      return true;
    }
    case sym("string-append"):
    {
      return true;
    }
    case sym("cat"):
    {
      return true;
    }
    case sym("substring"):
    {
      return true;
    }
    case sym("sub"):
    {
      return true;
    }
    case sym("char-code-at"):
    {
      return true;
    }
    case sym("byte"):
    {
      return true;
    }
    case sym("symbol-to-string"):
    {
      return true;
    }
    case sym("string-to-symbol"):
    {
      return true;
    }
    case sym("sym"):
    {
      return true;
    }
    case sym("number-to-string"):
    {
      return true;
    }
    case sym("str"):
    {
      return true;
    }
    case sym("string-to-number"):
    {
      return true;
    }
    case sym("int"):
    {
      return true;
    }
    case sym("f64"):
    {
      return true;
    }
    case sym("len"):
    {
      return true;
    }
    case sym("at"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Return true if a symbol is any reserved special form, pure builtin, or impure builtin. */
function xanReservedOpP(sym_2) {
  return al_or(xanSpecialHeadP(sym_2), () => al_or(xanPureBuiltinP(sym_2), () => xanImpureOpP(sym_2)));
}

/**
 * Module name validation & flattening
 * Validate the leading ASCII letter or underscore of a module-name path segment.
 */
function xanModSegStartP(c) {
  return (
    (al_bool((c >= 65n)) && al_bool((c <= 90n))) ||
    ((al_bool((c >= 97n)) && al_bool((c <= 122n))) || al_bool((c === 95n)))
  );
}

/** Validate subsequent characters (letter, digit, underscore, hyphen) in a module-name segment. */
function xanModSegCharP(c) {
  return al_or(
    xanModSegStartP(c),
    () => ((al_bool((c >= 48n)) && al_bool((c <= 57n))) || al_bool((c === 45n)))
  );
}

/** Validate dot-separated module name segments (up to 8 segments, no empty segments). */
function xanModValidNameLoop(s, i, n, segLen, segCnt) {
  if ((i >= n)) {
    return (al_bool((segLen > 0n)) && al_bool((segCnt <= 8n)));
  } else {
    const c = al_at(s, i);
    if ((c === 46n)) {
      if (((segLen === 0n) || (segCnt >= 8n))) {
        return null;
      } else {
        return xanModValidNameLoop(s, al_wrap((i + 1n)), n, 0n, al_wrap((segCnt + 1n)));
      }
    } else if ((segLen === 0n)) {
      if (al_truthy(xanModSegStartP(c))) {
        return xanModValidNameLoop(s, al_wrap((i + 1n)), n, 1n, segCnt);
      } else {
        return null;
      }
    } else if (al_truthy(xanModSegCharP(c))) {
      return xanModValidNameLoop(s, al_wrap((i + 1n)), n, al_wrap((segLen + 1n)), segCnt);
    } else {
      return null;
    }
  }
}

/** Validate module name syntax (1..64 chars, valid dot-separated segments, no path traversal). */
function xanModValidNameP(s) {
  return (
    stringp(s)
      ? (
        (al_len(s) >= 1n)
          ? ((al_len(s) <= 64n) ? xanModValidNameLoop(s, 0n, al_len(s), 0n, 1n) : null)
          : null
      )
      : null
  );
}

/** Find the index of the final '/' byte in a symbol/module string, or -1 if none. */
function xanLastSlashLoop(s, i, last) {
  if ((i >= al_len(s))) {
    return last;
  } else {
    return xanLastSlashLoop(s, al_wrap((i + 1n)), ((al_at(s, i) === 47n) ? i : last));
  }
}

/** Return true if a string contains a '/' qualified-reference separator. */
function xanHasSlashP(s) {
  return al_bool((xanLastSlashLoop(s, 0n, -1n) >= 0n));
}

/** Construct the flattened module-qualified symbol <module>__<name>. */
function xanModQualSym(mname, name) {
  return stringToSymbol((mname + "__" + name));
}

/** Fast-path check for whether a program contains any top-level module or import forms. */
function xanModHasFormsP(forms) {
  if ((forms === null)) {
    return null;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      (al_eq(head(f), sym("module")) || al_eq(head(f), sym("import"))))) {
      return true;
    } else {
      return xanModHasFormsP(tail(forms));
    }
  }
}

/** Parse a plain or parameterized struct/data/type header into (name . type-params). */
function xanParseTypeHeader(hdr) {
  if ((symbolp(hdr) && (!(hdr === null)) && (!(al_eq(hdr, true))))) {
    return cons(hdr, null);
  } else if ((pairp(hdr) &&
    al_truthy(xanProperListP(hdr)) &&
    (xanProperListLen(hdr) >= 2n) &&
    symbolp(head(hdr)) &&
    (!(head(hdr) === null)) &&
    (!(al_eq(head(hdr), true))) &&
    al_truthy(xanAllSymbolsP(tail(hdr))))) {
    return hdr;
  } else {
    return null;
  }
}

/** Parse a plain or polymorphic def/defun/def- header into (name . type-params). */
function xanParseDefHeader(hdr) {
  return xanParseTypeHeader(hdr);
}

/**
 * Tail-recursively validate generic/function type parameters against builtins, sigils, slashes, and duplicates,
 * admitting Wave-T9B effect binders (!e) alongside value type parameters.
 */
function xanValidateTparamsLoop(tps, seen, ctx) {
  if ((tps === null)) {
    return cons(true, null);
  } else {
    const tp = head(tps);
    if (((!symbolp(tp)) || (tp === null) || al_eq(tp, true))) {
      return cons(null, ("Invalid type parameter in " + ctx + ": " + String(tp)));
    } else {
      const raw = String(tp);
      const low = stringDowncase(raw);
      if (((al_len(raw) > 0n) && (al_at(raw, 0n) === 33n))) {
        if ((!al_truthy(xanEffVarP(tp)))) {
          return cons(null, ("Invalid effect parameter '" + raw + "' in " + ctx));
        } else if (seen.has(low)) {
          return cons(null, ("Duplicate effect parameter '" + low + "' in " + ctx));
        } else {
          return xanValidateTparamsLoop(tail(tps), mapPut(seen, low, true), ctx);
        }
      } else if (((al_len(raw) === 0n) || al_truthy(xanHasSlashP(raw)) || al_truthy(xanBuiltinTypeNameP(low)))) {
        return cons(null, ("Invalid type parameter '" + raw + "' in " + ctx));
      } else if (seen.has(low)) {
        return cons(null, ("Duplicate type parameter '" + low + "' in " + ctx));
      } else {
        return xanValidateTparamsLoop(tail(tps), mapPut(seen, low, true), ctx);
      }
    }
  }
}

/** Validate a list of type parameter symbols for struct, data, or type alias declarations. */
function xanValidateTparams(tps, ctx) {
  return xanValidateTparamsLoop(tps, new Map(), ctx);
}

/** Build the positional effect-binder flag list of a struct/data/type header, or nil when it binds no effects. */
function xanTparamEpflagsLoop(tps, any, acc) {
  if ((tps === null)) {
    if (al_truthy(any)) {
      return reverse(acc);
    } else {
      return null;
    }
  } else {
    const e = xanSymBangP(head(tps));
    return xanTparamEpflagsLoop(tail(tps), (al_truthy(any) ? any : e), cons(e, acc));
  }
}

/** Return the positional effect-binder flags of a type header so use sites can check each argument's position. */
function xanTparamEpflags(tps) {
  return xanTparamEpflagsLoop(tps, null, null);
}

/** Encode a declared type's arity, folding in positional effect flags only when the header binds effect parameters. */
function xanTmapEntry(tps) {
  const fl = xanTparamEpflags(tps);
  if ((fl === null)) {
    return xanProperListLen(tps);
  } else {
    return cons(xanProperListLen(tps), fl);
  }
}

/** Read the declared arity of a type name whose tmap entry may be a bare count or a (count . effect-flags) pair. */
function xanTmapArity(tmap, tn) {
  const v = tmap.get(tn);
  if (pairp(v)) {
    return head(v);
  } else {
    return v;
  }
}

/** Read the positional effect-binder flags of a declared type name, or nil when it binds only value parameters. */
function xanTmapEpflags(tmap, tn) {
  const v = tmap.get(tn);
  if (pairp(v)) {
    return tail(v);
  } else {
    return null;
  }
}

/** Tail-recursively split and validate polymorphic function header params into value type params and !e effect params. */
function xanSplitDefParamsLoop(ps, seenTp, seenEp, tps, eps, ctx) {
  if ((ps === null)) {
    return cons(true, cons(reverse(tps), reverse(eps)));
  } else {
    const p = head(ps);
    if (((!symbolp(p)) || (p === null) || al_eq(p, true))) {
      return cons(null, ("Invalid parameter in " + ctx + ": " + String(p)));
    } else {
      const raw = String(p);
      const low = stringDowncase(raw);
      if (((al_len(raw) > 0n) && (al_at(raw, 0n) === 33n))) {
        if ((!al_truthy(xanEffVarP(p)))) {
          return cons(null, ("Invalid effect parameter '" + raw + "' in " + ctx));
        } else if (seenEp.has(low)) {
          return cons(null, ("Duplicate effect parameter '" + low + "' in " + ctx));
        } else {
          return xanSplitDefParamsLoop(tail(ps), seenTp, mapPut(seenEp, low, true), tps, cons(p, eps), ctx);
        }
      } else if (((al_len(raw) === 0n) || al_truthy(xanHasSlashP(raw)) || al_truthy(xanBuiltinTypeNameP(low)))) {
        return cons(null, ("Invalid type parameter '" + raw + "' in " + ctx));
      } else if (seenTp.has(low)) {
        return cons(null, ("Duplicate type parameter '" + low + "' in " + ctx));
      } else {
        return xanSplitDefParamsLoop(tail(ps), mapPut(seenTp, low, true), seenEp, cons(p, tps), eps, ctx);
      }
    }
  }
}

/** Split and validate def/def-/defun/defun-local header parameters into (tparams . eparams). */
function xanSplitDefParams(ps, ctx) {
  return xanSplitDefParamsLoop(ps, new Map(), new Map(), null, null, ctx);
}

/** Return true if a token is the '&rest' variadic parameter keyword. */
function xanRestKwP(x) {
  return (symbolp(x) && al_equal(stringDowncase(String(x)), "&rest"));
}

/** Validate that an alias-expanded &rest parameter type is bare list or parameterized (list T). */
function xanRestTypeValidP(ty) {
  if (symbolp(ty)) {
    return al_equal(stringDowncase(String(ty)), "list");
  } else if ((pairp(ty) &&
    al_truthy(xanProperListP(ty)) &&
    (xanProperListLen(ty) === 2n) &&
    symbolp(head(ty)))) {
    return al_equal(stringDowncase(String(head(ty))), "list");
  } else {
    return null;
  }
}

/** Parse mixed bare symbol and typed (sym T) binder items for bind/mv-let, rejecting duplicates and malformed entries. */
function xanParseBindSpecsLoop(specs, seen, names, hasT, acc, ctx) {
  if ((specs === null)) {
    return cons(true, [reverse(names), reverse(acc), hasT]);
  } else {
    const s = head(specs);
    if ((symbolp(s) && (!(s === null)) && (!(al_eq(s, true))) && (!al_truthy(xanRestKwP(s))))) {
      if (seen.has(s)) {
        return cons(null, ("Duplicate binder '" + String(s) + "' in " + ctx));
      } else {
        return xanParseBindSpecsLoop(tail(specs), mapPut(seen, s, true), cons(s, names), hasT, cons([s, null, null], acc), ctx);
      }
    } else if ((pairp(s) &&
      al_truthy(xanProperListP(s)) &&
      (xanProperListLen(s) === 2n) &&
      symbolp(head(s)) &&
      (!(head(s) === null)) &&
      (!(al_eq(head(s), true))) &&
      (!al_truthy(xanRestKwP(head(s)))))) {
      const nm = head(s);
      const ty = head(tail(s));
      if (seen.has(nm)) {
        return cons(null, ("Duplicate binder '" + String(nm) + "' in " + ctx));
      } else {
        return xanParseBindSpecsLoop(tail(specs), mapPut(seen, nm, true), cons(nm, names), true, cons([nm, true, ty], acc), ctx);
      }
    } else {
      return cons(null, ("Malformed binder in " + ctx + ": " + String(s)));
    }
  }
}

/** Parse a non-empty bind/mv-let binder list into (vec names parsed-specs has-typed). */
function xanParseBindSpecs(specs, ctx) {
  if (((!al_truthy(xanProperListP(specs))) || (specs === null))) {
    return cons(null, ("Malformed binder list in " + ctx));
  } else {
    return xanParseBindSpecsLoop(specs, new Map(), null, null, null, ctx);
  }
}

/** Parse one trailing &rest lambda parameter (bare xs or typed (xs T)), rejecting duplicates and extra items. */
function xanParseLambdaRest(tail_2, seen, names, hasT, acc, ctx) {
  if (((tail_2 === null) || (!pairp(tail_2)) || (!(tail(tail_2) === null)))) {
    return cons(null, ("Malformed &rest parameter in " + ctx + ": expected exactly one trailing parameter"));
  } else {
    const p = head(tail_2);
    if ((symbolp(p) && (!(p === null)) && (!(al_eq(p, true))) && (!al_truthy(xanRestKwP(p))))) {
      if (seen.has(p)) {
        return cons(null, ("Duplicate lambda parameter '" + String(p) + "' in " + ctx));
      } else {
        return cons(true, [reverse(cons(p, names)), reverse(acc), hasT, true, [p, null, null]]);
      }
    } else if ((pairp(p) &&
      al_truthy(xanProperListP(p)) &&
      (xanProperListLen(p) === 2n) &&
      symbolp(head(p)) &&
      (!(head(p) === null)) &&
      (!(al_eq(head(p), true))) &&
      (!al_truthy(xanRestKwP(head(p)))))) {
      const nm = head(p);
      const ty = head(tail(p));
      if (seen.has(nm)) {
        return cons(null, ("Duplicate lambda parameter '" + String(nm) + "' in " + ctx));
      } else {
        return cons(true, [reverse(cons(nm, names)), reverse(acc), true, true, [nm, true, ty]]);
      }
    } else {
      return cons(null, ("Malformed &rest lambda parameter in " + ctx + ": " + String(p)));
    }
  }
}

/** Parse mixed bare symbol, typed (sym T), and trailing &rest lambda params into (vec pnames pspecs has-typed has-rest rest-spec). */
function xanParseLambdaParamsLoop(ps, seen, names, hasT, acc, ctx) {
  if ((ps === null)) {
    return cons(true, [reverse(names), reverse(acc), hasT, null, null]);
  } else {
    const p = head(ps);
    if (al_truthy(xanRestKwP(p))) {
      return xanParseLambdaRest(tail(ps), seen, names, hasT, acc, ctx);
    } else if ((symbolp(p) && (!(p === null)) && (!(al_eq(p, true))))) {
      if (seen.has(p)) {
        return cons(null, ("Duplicate lambda parameter '" + String(p) + "' in " + ctx));
      } else {
        return xanParseLambdaParamsLoop(tail(ps), mapPut(seen, p, true), cons(p, names), hasT, cons([p, null, null], acc), ctx);
      }
    } else if ((pairp(p) &&
      al_truthy(xanProperListP(p)) &&
      (xanProperListLen(p) === 2n) &&
      symbolp(head(p)) &&
      (!(head(p) === null)) &&
      (!(al_eq(head(p), true))) &&
      (!al_truthy(xanRestKwP(head(p)))))) {
      const nm = head(p);
      const ty = head(tail(p));
      if (seen.has(nm)) {
        return cons(null, ("Duplicate lambda parameter '" + String(nm) + "' in " + ctx));
      } else {
        return xanParseLambdaParamsLoop(tail(ps), mapPut(seen, nm, true), cons(nm, names), true, cons([nm, true, ty], acc), ctx);
      }
    } else {
      return cons(null, ("Malformed lambda parameter in " + ctx + ": " + String(p)));
    }
  }
}

/** Parse (lambda params [-> RetType] body...) into (vec pnames pspecs has-typed has-ret ret-ty body has-rest rest-spec). */
function xanSplitLambda(expr, ctx) {
  if (((!pairp(expr)) ||
    (!al_truthy(xanProperListP(expr))) ||
    (xanProperListLen(expr) < 3n) ||
    (!al_truthy(xanProperListP(head(tail(expr))))))) {
    return cons(null, ("Malformed lambda in " + ctx));
  } else {
    return xanLetOk((pv(xanParseLambdaParamsLoop(head(tail(expr)), new Map(), null, null, null, ctx)))(), (() => {
      const rest = tail(tail(expr));
      if ((pairp(rest) && al_truthy(xanArrowSymP(head(rest))))) {
        if (((!pairp(tail(rest))) || (!pairp(tail(tail(rest)))))) {
          return cons(null, ("Malformed lambda return annotation or empty body in " + ctx));
        } else {
          return cons(
            true,
            [
              al_at(pv, 0n),
              al_at(pv, 1n),
              al_at(pv, 2n),
              true,
              head(tail(rest)),
              tail(tail(rest)),
              al_at(pv, 3n),
              al_at(pv, 4n)
            ]
          );
        }
      } else if ((rest === null)) {
        return cons(null, ("Empty lambda body in " + ctx));
      } else {
        return cons(
          true,
          [al_at(pv, 0n), al_at(pv, 1n), al_at(pv, 2n), null, null, rest, al_at(pv, 3n), al_at(pv, 4n)]
        );
      }
    })());
  }
}

/** Non-failing extractor collecting bound symbol names from mixed bare, typed (sym T), and &rest binder lists. */
function xanExtractBinderNames(specs, acc) {
  if ((!pairp(specs))) {
    return reverse(acc);
  } else if (al_truthy(xanRestKwP(head(specs)))) {
    return xanExtractBinderNames(tail(specs), acc);
  } else if (symbolp(head(specs))) {
    return xanExtractBinderNames(tail(specs), cons(head(specs), acc));
  } else if ((pairp(head(specs)) && symbolp(head(head(specs))))) {
    return xanExtractBinderNames(tail(specs), cons(head(head(specs)), acc));
  } else {
    return xanExtractBinderNames(tail(specs), acc);
  }
}

/** Register module-local struct field accessors and updaters while forbidding builtin shadowing. */
function xanModAddStructNames(nstr, fields, defmap) {
  if ((fields === null)) {
    return cons(true, defmap);
  } else {
    const f0 = head(fields);
    const fsym = (pairp(f0) ? head(f0) : f0);
    if (((!symbolp(fsym)) ||
      (fsym === null) ||
      al_eq(fsym, true) ||
      al_truthy(xanHasSlashP(String(fsym))))) {
      return xanErrCat("Module error: invalid struct field in ", nstr);
    } else {
      const fnm = stringDowncase(String(fsym));
      const getNm = (nstr + "-" + fnm);
      const withNm = (nstr + "-with-" + fnm);
      if ((al_truthy(xanReservedOpP(stringToSymbol(getNm))) ||
        al_truthy(xanReservedOpP(stringToSymbol(withNm))))) {
        return xanErrCat("Module error: struct accessor/updater shadows builtin in ", nstr);
      } else {
        const d1 = mapPut(defmap, getNm, true);
        const d2 = mapPut(d1, withNm, true);
        return xanModAddStructNames(nstr, tail(fields), d2);
      }
    }
  }
}

/** Register module-local ADT variant field accessors while forbidding builtin shadowing. */
function xanModAddDataVarFields(vn, fspecs, defmap) {
  if ((fspecs === null)) {
    return cons(true, defmap);
  } else {
    const f0 = head(fspecs);
    const fsym = (pairp(f0) ? head(f0) : f0);
    if (((!symbolp(fsym)) ||
      (fsym === null) ||
      al_eq(fsym, true) ||
      al_truthy(xanHasSlashP(String(fsym))))) {
      return xanErrCat("Module error: invalid field in variant ", vn);
    } else {
      const accNm = (vn + "-" + stringDowncase(String(fsym)));
      if (al_truthy(xanReservedOpP(stringToSymbol(accNm)))) {
        return cons(null, ("Module error: variant accessor '" + accNm + "' shadows builtin"));
      } else {
        return xanModAddDataVarFields(vn, tail(fspecs), mapPut(defmap, accNm, true));
      }
    }
  }
}

/** Register module-local ADT variant constructors, predicates, and nullary/ctor tags. */
function xanModAddDataVars(tname, vars, defmap, adtset) {
  if ((vars === null)) {
    return cons(true, cons(defmap, adtset));
  } else {
    const v = head(vars);
    const vsym = (symbolp(v) ? v : (pairp(v) ? head(v) : null));
    if (((!symbolp(vsym)) ||
      (vsym === null) ||
      al_eq(vsym, true) ||
      al_truthy(xanHasSlashP(String(vsym))))) {
      return xanErrCat("Module error: invalid variant in ", tname);
    } else {
      const vn = stringDowncase(String(vsym));
      const fspecs = (symbolp(v) ? null : (al_truthy(xanProperListP(tail(v))) ? tail(v) : null));
      if ((al_truthy(xanReservedOpP(vsym)) || al_truthy(xanReservedOpP(stringToSymbol((vn + "-p")))))) {
        return cons(null, ("Module error: variant '" + vn + "' shadows builtin/special op"));
      } else {
        const d1 = mapPut(mapPut(defmap, (vn + "-p"), true), vn, true);
        return xanLetOk((fr(xanModAddDataVarFields(vn, fspecs, d1)))(), (() => {
          const a1 = mapPut(adtset, vn, ((fspecs === null) ? sym("nullary") : sym("ctor")));
          return xanModAddDataVars(tname, tail(vars), fr, a1);
        })());
      }
    }
  }
}

/** Collect and validate symbol names from an (export ...) declaration, rejecting duplicates. */
function xanModCollectExps(syms, mname, exps, seen) {
  if ((syms === null)) {
    return cons(true, cons(exps, seen));
  } else {
    const s = head(syms);
    if (((!symbolp(s)) || (s === null) || al_eq(s, true) || al_truthy(xanHasSlashP(String(s))))) {
      return xanErrCat("Module error: invalid export in module ", mname);
    } else {
      const nm = stringDowncase(String(s));
      if (seen.has(nm)) {
        return cons(null, ("Module error: duplicate export '" + nm + "' in module " + mname));
      } else {
        return xanModCollectExps(tail(syms), mname, cons(nm, exps), mapPut(seen, nm, true));
      }
    }
  }
}

/** Scan module body -> (cons t (vec exps defmap typmap adtset imps)) */
function xanModScanBody(body, mname, exps, expseen, defmap, typmap, adtset, imps) {
  if ((body === null)) {
    return cons(true, [reverse(exps), defmap, typmap, adtset, reverse(imps)]);
  } else {
    const f = head(body);
    if (((!pairp(f)) || (!al_truthy(xanProperListP(f))) || (!symbolp(head(f))))) {
      return xanErrCat("Module error: malformed form inside module ", mname);
    } else {
      const hd = head(f);
      if (al_eq(hd, sym("module"))) {
        return cons(null, "Module error: nested modules are not allowed");
      } else if (al_eq(hd, sym("import"))) {
        if (((tail(f) === null) ||
          (!symbolp(head(tail(f)))) ||
          (!al_truthy(xanModValidNameP(stringDowncase(String(head(tail(f))))))))) {
          return xanErrCat("Module error: invalid import inside module ", mname);
        } else {
          return xanModScanBody(tail(body), mname, exps, expseen, defmap, typmap, adtset, cons(f, imps));
        }
      } else if (al_eq(hd, sym("export"))) {
        return xanLetOk((er(xanModCollectExps(tail(f), mname, exps, expseen)))(), xanModScanBody(tail(body), mname, head(er), tail(er), defmap, typmap, adtset, imps));
      } else if (al_truthy(xanDefHeadP(hd))) {
        const hdr = (pairp(tail(f)) ? xanParseDefHeader(head(tail(f))) : null);
        if (((xanProperListLen(f) < 4n) ||
          (hdr === null) ||
          al_truthy(xanHasSlashP(String(head(hdr)))) ||
          (!(al_truthy(xanProperListP(nth(2n, f))))))) {
          return xanErrCat("Module error: invalid def in module ", mname);
        } else if (al_truthy(xanReservedOpP(head(hdr)))) {
          return cons(
            null,
            ("Module error: cannot redefine builtin/special op '" + String(head(hdr)) + "' in module " + mname)
          );
        } else {
          return xanLetOk((_tchk(xanSplitDefParams(tail(hdr), ("def " + String(head(hdr)) + " in module " + mname))))(), xanModScanBody(tail(body), mname, exps, expseen, mapPut(defmap, stringDowncase(String(head(hdr))), true), typmap, adtset, imps));
        }
      } else if (al_eq(hd, sym("type"))) {
        const hdr = ((xanProperListLen(f) === 3n) ? xanParseTypeHeader(head(tail(f))) : null);
        if (((hdr === null) ||
          al_truthy(xanHasSlashP(String(head(hdr)))) ||
          al_truthy(xanSymBangP(head(hdr))))) {
          return xanErrCat("Module error: invalid type alias in module ", mname);
        } else {
          const tn = stringDowncase(String(head(hdr)));
          if ((al_truthy(xanReservedOpP(head(hdr))) || al_truthy(xanBuiltinTypeNameP(tn)))) {
            return cons(
              null,
              ("Module error: type alias '" + tn + "' shadows reserved/builtin name in module " + mname)
            );
          } else {
            return xanLetOk((_tchk(xanValidateTparams(tail(hdr), ("type " + tn + " in module " + mname))))(), xanModScanBody(tail(body), mname, exps, expseen, defmap, mapPut(typmap, tn, true), adtset, imps));
          }
        }
      } else if ((al_eq(hd, sym("struct")) || al_eq(hd, sym("defstruct")))) {
        const hdr = (pairp(tail(f)) ? xanParseTypeHeader(head(tail(f))) : null);
        if (((hdr === null) || al_truthy(xanHasSlashP(String(head(hdr)))))) {
          return xanErrCat("Module error: invalid struct in module ", mname);
        } else {
          const tn = stringDowncase(String(head(hdr)));
          if ((al_truthy(xanReservedOpP(head(hdr))) ||
            al_truthy(xanReservedOpP(stringToSymbol(("make-" + tn)))) ||
            al_truthy(xanReservedOpP(stringToSymbol((tn + "-p")))))) {
            return cons(null, ("Module error: struct '" + tn + "' shadows builtin/special op in module " + mname));
          } else {
            return xanLetOk((_tchk(xanValidateTparams(tail(hdr), ("struct " + tn + " in module " + mname))))(), (() => {
              const d0 = mapPut(mapPut(mapPut(defmap, ("make-" + tn), true), (tn + "-p"), true), tn, true);
              return xanLetOk((sr(xanModAddStructNames(tn, tail(tail(f)), d0)))(), xanModScanBody(tail(body), mname, exps, expseen, sr, mapPut(typmap, tn, true), adtset, imps));
            })());
          }
        }
      } else if (al_eq(hd, sym("data"))) {
        const hdr = (pairp(tail(f)) ? xanParseTypeHeader(head(tail(f))) : null);
        if (((hdr === null) || al_truthy(xanHasSlashP(String(head(hdr)))))) {
          return xanErrCat("Module error: invalid data in module ", mname);
        } else {
          const tn = stringDowncase(String(head(hdr)));
          if ((al_truthy(xanReservedOpP(head(hdr))) || al_truthy(xanReservedOpP(stringToSymbol((tn + "-p")))))) {
            return cons(null, ("Module error: data '" + tn + "' shadows builtin/special op in module " + mname));
          } else {
            return xanLetOk((_tchk(xanValidateTparams(tail(hdr), ("data " + tn + " in module " + mname))))(vr(xanModAddDataVars(tn, tail(tail(f)), mapPut(defmap, (tn + "-p"), true), adtset))), xanModScanBody(tail(body), mname, exps, expseen, head(vr), mapPut(typmap, tn, true), tail(vr), imps));
          }
        }
      } else if ((al_eq(hd, sym("law")) || al_eq(hd, sym("bidi-law")) || al_eq(hd, sym("verify-theorem")))) {
        return xanModScanBody(tail(body), mname, exps, expseen, defmap, typmap, adtset, imps);
      } else {
        return cons(null, ("Module error: unsupported form (" + String(hd) + ") inside module " + mname));
      }
    }
  }
}

/** Verify that every symbol listed in a module's export set is actually defined in that module. */
function xanModVerifyExports(exps, defmap, typmap, mname) {
  if ((exps === null)) {
    return cons(true, null);
  } else {
    const nm = head(exps);
    if ((defmap.has(nm) || typmap.has(nm))) {
      return xanModVerifyExports(tail(exps), defmap, typmap, mname);
    } else {
      return cons(null, ("Module error: exported name '" + nm + "' not defined in module " + mname));
    }
  }
}

/** Parse :as alias and :only symbol-list options on an (import ...) form. */
function xanModParseImportOpts(opts, alias, onlys, hasOnly) {
  if ((opts === null)) {
    return cons(true, [alias, onlys, hasOnly]);
  } else {
    const kw = head(opts);
    if ((symbolp(kw) &&
      al_equal(stringDowncase(String(kw)), ":as") &&
      pairp(tail(opts)) &&
      symbolp(head(tail(opts))) &&
      (!al_truthy(xanHasSlashP(String(head(tail(opts)))))))) {
      return xanModParseImportOpts(tail(tail(opts)), stringDowncase(String(head(tail(opts)))), onlys, hasOnly);
    } else if ((symbolp(kw) &&
      al_equal(stringDowncase(String(kw)), ":only") &&
      pairp(tail(opts)) &&
      al_truthy(xanProperListP(head(tail(opts)))) &&
      al_truthy(xanAllSymbolsP(head(tail(opts)))))) {
      return xanModParseImportOpts(tail(tail(opts)), alias, head(tail(opts)), true);
    } else {
      return cons(null, "Module error: invalid import option");
    }
  }
}

/** Convert a list of symbols or strings into a lowercased string membership map. */
/** @template A @param {readonly A[]} syms @param {XanStrSet} m @returns {XanStrSet} */
function xanModListToStrSet(syms, m) {
  if ((syms === null)) {
    return m;
  } else {
    return xanModListToStrSet(tail(syms), mapPut(m, stringDowncase(String(head(syms))), true));
  }
}

/** Verify that every symbol requested in an import's :only list is exported by the target module. */
/** @param {XanSymList} onlys @param {XanStrSet} expSet @param {string} target @returns {XanResPair} */
function xanModCheckOnlyExported(onlys, expSet, target) {
  if ((onlys === null)) {
    return cons(true, null);
  } else {
    const nm = stringDowncase(String(head(onlys)));
    if (expSet.has(nm)) {
      return xanModCheckOnlyExported(tail(onlys), expSet, target);
    } else {
      return cons(null, ("Module error: '" + nm + "' is not exported by module " + target));
    }
  }
}

/** Check whether an imported symbol's (module . name) origin is a nullary ADT constructor. */
function xanModIsNullaryOrigP(orig, mods) {
  return (
    pairp(orig) &&
    (
      al_bool(mods.has(head(orig))) &&
      al_eq((al_at(mods.get(head(orig)), 3n)).get(tail(orig)), sym("nullary"))
    )
  );
}

/** Merge a module's unqualified exports into an import environment, tracking ambiguities and nullary ADT origins. */
function xanModAddUnqualExps(exps, target, onlySet, hasOnly, mods, umap, amb, uorig) {
  if ((exps === null)) {
    return [umap, amb, uorig];
  } else {
    const nm = head(exps);
    if ((al_truthy(hasOnly) && (!onlySet.has(nm)))) {
      return xanModAddUnqualExps(tail(exps), target, onlySet, hasOnly, mods, umap, amb, uorig);
    } else {
      const q = xanModQualSym(target, nm);
      if ((umap.has(nm) && (!(al_eq(umap.get(nm), q))))) {
        const oldO = al_map_get_or(uorig, nm, null);
        const anyNull = (
          al_eq(oldO, sym("amb-null"))
            ? true
            : al_or(xanModIsNullaryOrigP(oldO, mods), () => xanModIsNullaryOrigP(cons(target, nm), mods))
        );
        const uorig1 = (al_truthy(anyNull) ? mapPut(uorig, nm, sym("amb-null")) : mapDel(uorig, nm));
        return xanModAddUnqualExps(tail(exps), target, onlySet, hasOnly, mods, umap, mapPut(amb, nm, true), uorig1);
      } else {
        return xanModAddUnqualExps(tail(exps), target, onlySet, hasOnly, mods, mapPut(umap, nm, q), amb, mapPut(uorig, nm, cons(target, nm)));
      }
    }
  }
}

/** Build import resolution tables: (vec unqual-map ambig-map alias-map imported-set unqual-origin) */
function xanModBuildImpenv(imps, curMod, mods, umap, amb, amap, iset, uorig) {
  if ((imps === null)) {
    return cons(true, [umap, amb, amap, iset, uorig]);
  } else {
    const f = head(imps);
    const target = stringDowncase(String(head(tail(f))));
    if (((!(curMod === null)) && al_equal(target, curMod))) {
      return cons(null, ("Module error: circular import " + curMod + " -> " + curMod));
    } else if ((!mods.has(target))) {
      return cons(null, ("Module error: unknown imported module '" + target + "'"));
    } else {
      return xanLetOk((ov(xanModParseImportOpts(tail(tail(f)), null, null, null)))(), (() => {
        const alias = al_at(ov, 0n);
        const onlys = al_at(ov, 1n);
        const hasOnly = al_at(ov, 2n);
        const minfo = mods.get(target);
        const exps = al_at(minfo, 0n);
        const expset = al_at(minfo, 5n);
        return xanLetOk((cr((al_truthy(hasOnly) ? xanModCheckOnlyExported(onlys, expset, target) : cons(true, null))))(), (() => {
          const onlySet = (al_truthy(hasOnly) ? xanModListToStrSet(onlys, new Map()) : new Map());
          const amap1 = ((!(alias === null)) ? mapPut(amap, alias, target) : amap);
          const iset1 = mapPut(iset, target, true);
          if ((!(alias === null))) {
            return xanModBuildImpenv(tail(imps), curMod, mods, umap, amb, amap1, iset1, uorig);
          } else {
            const ur = xanModAddUnqualExps(exps, target, onlySet, hasOnly, mods, umap, amb, uorig);
            return xanModBuildImpenv(tail(imps), curMod, mods, al_at(ur, 0n), al_at(ur, 1n), amap1, iset1, al_at(ur, 2n));
          }
        })());
      })());
    }
  }
}

/** DFS cycle detection across modules */
function xanModCycleDfs(mname, mods, visiting, visited) {
  if (visiting.has(mname)) {
    return xanErrCat("Module error: circular import involving ", mname);
  } else if (visited.has(mname)) {
    return cons(true, visited);
  } else {
    const minfo = mods.get(mname);
    const imps = al_at(minfo, 4n);
    const vis1 = mapPut(visiting, mname, true);
    return xanModCycleImps(imps, mods, vis1, visited, mname);
  }
}

/** Traverse a module's import edges during DFS import-cycle detection. */
function xanModCycleImps(imps, mods, visiting, visited, cur) {
  if ((imps === null)) {
    return cons(true, mapPut(visited, cur, true));
  } else {
    const target = stringDowncase(String(head(tail(head(imps)))));
    if ((!mods.has(target))) {
      return xanErrCat("Module error: unknown module ", target);
    } else {
      return xanLetOk((r(xanModCycleDfs(target, mods, visiting, visited)))(), xanModCycleImps(tail(imps), mods, visiting, r, cur));
    }
  }
}

/** Rewrite identifier in module/top-level scope */
function xanModRewriteSym(sym_2, curMod, localDefs, localTyps, impenv, mods, bnd) {
  if (((!symbolp(sym_2)) || (sym_2 === null) || al_eq(sym_2, true) || bnd.has(sym_2))) {
    return cons(true, sym_2);
  } else {
    const s = stringDowncase(String(sym_2));
    const sl = xanLastSlashLoop(s, 0n, -1n);
    if ((sl >= 0n)) {
      const pfx = al_sub(s, 0n, sl);
      const nm = al_sub(s, al_wrap((sl + 1n)), al_len(s));
      const amap = al_at(impenv, 2n);
      const iset = al_at(impenv, 3n);
      const target = (amap.has(pfx) ? amap.get(pfx) : (iset.has(pfx) ? pfx : null));
      if ((target === null)) {
        return cons(null, ("Module error: unimported qualified reference '" + s + "'"));
      } else {
        const minfo = mods.get(target);
        const expset = al_at(minfo, 5n);
        if (expset.has(nm)) {
          return cons(true, xanModQualSym(target, nm));
        } else {
          return cons(null, ("Module error: '" + nm + "' is not exported by module " + target));
        }
      }
    } else if (((!(curMod === null)) && (localDefs.has(s) || localTyps.has(s)))) {
      return cons(true, xanModQualSym(curMod, s));
    } else if (((curMod === null) && (localDefs.has(s) || localTyps.has(s)))) {
      return cons(true, sym_2);
    } else if ((al_at(impenv, 1n)).has(s)) {
      return cons(null, ("Module error: ambiguous unqualified import '" + s + "'"));
    } else if ((al_at(impenv, 0n)).has(s)) {
      return cons(true, (al_at(impenv, 0n)).get(s));
    } else {
      return cons(true, sym_2);
    }
  }
}

/** Qualify user-defined type references inside a type expression during module flattening. */
function xanModRwType(ty, curMod, localTyps, impenv, mods, tparams) {
  if (symbolp(ty)) {
    if ((tparams.has(ty) ||
      al_truthy(xanKnownPrimTypeP(ty)) ||
      al_truthy((() => {
        const s = stringDowncase(String(ty));
        return (
          al_equal(s, "fn") ||
          (
            al_equal(s, "function") ||
            (
              al_equal(s, "values") ||
              (
                al_equal(s, "struct") ||
                (
                  al_equal(s, "?") ||
                  (al_equal(s, "or") || (al_equal(s, "nil") || (al_equal(s, "tuple") || al_equal(s, "future"))))
                )
              )
            )
          )
        );
      })()))) {
      return cons(true, ty);
    } else {
      return xanModRewriteSym(ty, curMod, new Map(), localTyps, impenv, mods, tparams);
    }
  } else if ((pairp(ty) && al_truthy(xanProperListP(ty)))) {
    if ((symbolp(head(ty)) &&
      al_equal(stringDowncase(String(head(ty))), "fn") &&
      ((xanProperListLen(ty) === 3n) || (xanProperListLen(ty) === 4n)) &&
      al_truthy(xanProperListP(head(tail(ty)))))) {
      return xanLetOk((pr(xanModRwTypeList(head(tail(ty)), curMod, localTyps, impenv, mods, tparams, null)))(rr(xanModRwType(nth(2n, ty), curMod, localTyps, impenv, mods, tparams))), (
        (xanProperListLen(ty) === 4n)
          ? cons(true, [head(ty), pr, rr, nth(3n, ty)])
          : cons(true, [head(ty), pr, rr])
      ));
    } else {
      return xanModRwTypeList(ty, curMod, localTyps, impenv, mods, tparams, null);
    }
  } else {
    return cons(true, ty);
  }
}

/** Qualify a list of type argument expressions during module flattening. */
function xanModRwTypeList(xs, curMod, localTyps, impenv, mods, tparams, acc) {
  if ((xs === null)) {
    return cons(true, reverse(acc));
  } else {
    return xanLetOk((r(xanModRwType(head(xs), curMod, localTyps, impenv, mods, tparams)))(), xanModRwTypeList(tail(xs), curMod, localTyps, impenv, mods, tparams, cons(r, acc)));
  }
}

/** Rewrite symbol references across a list of expressions in module scope. */
function xanModRwExprList(xs, curMod, ldefs, ltyps, impenv, mods, tparams, bnd, acc) {
  if ((xs === null)) {
    return cons(true, reverse(acc));
  } else {
    return xanLetOk((r(xanModRwExpr(head(xs), curMod, ldefs, ltyps, impenv, mods, tparams, bnd)))(), xanModRwExprList(tail(xs), curMod, ldefs, ltyps, impenv, mods, tparams, bnd, cons(r, acc)));
  }
}

/** Parse a let/let* /par-let binding LHS as either a bare symbol or a typed `(sym type)` pair, rejecting `&rest`. */
function xanLetLhsParts(lhs) {
  if ((symbolp(lhs) && (!(lhs === null)) && (!(al_eq(lhs, true))) && (!al_truthy(xanRestKwP(lhs))))) {
    return cons(lhs, null);
  } else if ((pairp(lhs) &&
    (xanProperListLen(lhs) === 2n) &&
    (!(head(tail(lhs)) === null)) &&
    symbolp(head(lhs)) &&
    (!(head(lhs) === null)) &&
    (!(al_eq(head(lhs), true))) &&
    (!al_truthy(xanRestKwP(head(lhs)))))) {
    return cons(head(lhs), head(tail(lhs)));
  } else {
    return null;
  }
}

/** Rewrite let/let* /par-let binding RHSes and optional type annotations, extending the local binder mask. */
function xanModRwLetBinds(binds, curMod, ldefs, ltyps, impenv, mods, tparams, evalBnd, bodyBnd, seqP, acc) {
  if ((binds === null)) {
    return cons(true, cons(reverse(acc), bodyBnd));
  } else {
    const b = head(binds);
    const lp = ((pairp(b) && (xanProperListLen(b) === 2n)) ? xanLetLhsParts(head(b)) : null);
    if ((lp === null)) {
      return cons(null, "Module error: malformed let binding");
    } else {
      return xanLetOk((nlhs(
        (
          (tail(lp) === null)
            ? cons(true, head(lp))
            : xanLetOk((nty(xanModRwType(tail(lp), curMod, ltyps, impenv, mods, tparams)))(), cons(true, [head(lp), nty]))
        )
      ))(vr(xanModRwExpr(head(tail(b)), curMod, ldefs, ltyps, impenv, mods, tparams, evalBnd))), (() => {
        const nbnd = mapPut(bodyBnd, head(lp), true);
        const neval = (al_truthy(seqP) ? nbnd : evalBnd);
        return xanModRwLetBinds(tail(binds), curMod, ldefs, ltyps, impenv, mods, tparams, neval, nbnd, seqP, cons([nlhs, vr], acc));
      })());
    }
  }
}

/** Rewrite mixed bare/typed binder lists (for bind/mv-let and lambda) in module scope. */
function xanModRwTypedSpecs(pspecs, curMod, ltyps, impenv, mods, tparams, acc) {
  if ((pspecs === null)) {
    return cons(true, reverse(acc));
  } else {
    const sp = head(pspecs);
    if (al_truthy(al_at(sp, 1n))) {
      return xanLetOk((tr(xanModRwType(al_at(sp, 2n), curMod, ltyps, impenv, mods, tparams)))(), xanModRwTypedSpecs(tail(pspecs), curMod, ltyps, impenv, mods, tparams, cons([al_at(sp, 0n), tr], acc)));
    } else {
      return xanModRwTypedSpecs(tail(pspecs), curMod, ltyps, impenv, mods, tparams, cons(al_at(sp, 0n), acc));
    }
  }
}

/**
 * Rewrite match patterns in module scope, distinguishing nullary ADT constructors from pattern variables (patterns are
 * pre-normalized by `xan-mnorm-eval`, so an `else` left here is an ordinary binder).
 */
function xanModRwPat(pat, curMod, ldefs, ltyps, impenv, mods, bnd) {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || stringp(pat))) {
    return cons(true, cons(pat, bnd));
  } else if (symbolp(pat)) {
    if (al_eq(pat, sym("_"))) {
      return cons(true, cons(pat, bnd));
    } else {
      const s = stringDowncase(String(pat));
      const isLocNull = (
        (!(curMod === null))
          ? (
            ldefs.has(s)
              ? (() => {
                const minfo = mods.get(curMod);
                return al_eq((al_at(minfo, 3n)).get(s), sym("nullary"));
              })()
              : null
          )
          : null
      );
      const impOrig = al_map_get_or(al_at(impenv, 4n), s, null);
      if (((!al_truthy(isLocNull)) &&
        (!((!(curMod === null)) && ldefs.has(s))) &&
        al_eq(impOrig, sym("amb-null")))) {
        return cons(
          null,
          ("Module error: ambiguous imported nullary ADT constructor '" + s + "' in match pattern")
        );
      } else if ((al_truthy(isLocNull) ||
        al_truthy(xanModIsNullaryOrigP(impOrig, mods)) ||
        al_truthy(xanHasSlashP(s)))) {
        return xanLetOk((rr(xanModRewriteSym(pat, curMod, ldefs, ltyps, impenv, mods, new Map())))(), cons(true, cons(rr, bnd)));
      } else {
        return cons(true, cons(pat, mapPut(bnd, pat, true)));
      }
    }
  } else if ((pairp(pat) && al_truthy(xanProperListP(pat)) && symbolp(head(pat)))) {
    const hd = head(pat);
    if ((al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")) || al_eq(hd, sym("__xan_float")))) {
      return cons(true, cons(pat, bnd));
    } else if ((al_eq(hd, sym("cons")) || al_eq(hd, sym("or")))) {
      return xanLetOk((ar(xanModRwPatList(tail(pat), curMod, ldefs, ltyps, impenv, mods, bnd, null)))(), cons(true, cons(cons(hd, head(ar)), tail(ar))));
    } else {
      return xanLetOk((hr(xanModRewriteSym(hd, curMod, ldefs, ltyps, impenv, mods, new Map())))(ar(xanModRwPatList(tail(pat), curMod, ldefs, ltyps, impenv, mods, bnd, null))), cons(true, cons(cons(hr, head(ar)), tail(ar))));
    }
  } else {
    return cons(true, cons(pat, bnd));
  }
}

/** Locate the final '__' separator index in a flattened symbol name so names containing '__' split cleanly. */
function xanFindLastDunderLoop(s, i, n, last) {
  if ((al_wrap((i + 1n)) >= n)) {
    return last;
  } else if (((al_at(s, i) === 95n) && (al_at(s, al_wrap((i + 1n))) === 95n))) {
    return xanFindLastDunderLoop(s, al_wrap((i + 2n)), n, i);
  } else {
    return xanFindLastDunderLoop(s, al_wrap((i + 1n)), n, last);
  }
}

/** Check whether a flattened mod__variant string names a nullary ADT constructor. */
function xanModIsNullaryQualP(qstr, mods) {
  const du = xanFindLastDunderLoop(qstr, 0n, al_len(qstr), -1n);
  if ((du < 0n)) {
    return null;
  } else {
    const mn = al_sub(qstr, 0n, du);
    const vn = al_sub(qstr, al_wrap((du + 2n)), al_len(qstr));
    if (mods.has(mn)) {
      return al_eq((al_at(mods.get(mn), 3n)).get(vn), sym("nullary"));
    } else {
      return null;
    }
  }
}

/** Rewrite a list of nested match sub-patterns while threading newly bound pattern variables. */
function xanModRwPatList(ps, curMod, ldefs, ltyps, impenv, mods, bnd, acc) {
  if ((ps === null)) {
    return cons(true, cons(reverse(acc), bnd));
  } else {
    return xanLetOk((r(xanModRwPat(head(ps), curMod, ldefs, ltyps, impenv, mods, bnd)))(), xanModRwPatList(tail(ps), curMod, ldefs, ltyps, impenv, mods, tail(r), cons(head(r), acc)));
  }
}

/** Rewrite match clause patterns, :when guards, and bodies in module scope. */
function xanModRwMatchClauses(cls, curMod, ldefs, ltyps, impenv, mods, tparams, bnd, acc) {
  if ((cls === null)) {
    return cons(true, reverse(acc));
  } else {
    const sr = xanSplitMatchClause(head(cls));
    if ((al_at(sr, 0n) === null)) {
      return cons(null, "Module error: malformed match clause");
    } else {
      return xanLetOk((pr(xanModRwPat(al_at(sr, 1n), curMod, ldefs, ltyps, impenv, mods, bnd)))(
        g1(
          (
            al_truthy(al_at(sr, 2n))
              ? xanModRwExpr(al_at(sr, 3n), curMod, ldefs, ltyps, impenv, mods, tparams, tail(pr))
              : cons(true, null)
          )
        ),
        b1(xanModRwExprList(al_at(sr, 4n), curMod, ldefs, ltyps, impenv, mods, tparams, tail(pr), null))
      ), (() => {
        const cl1 = (
          al_truthy(al_at(sr, 2n))
            ? cons(head(pr), cons(sym(":when"), cons(g1, b1)))
            : cons(head(pr), b1)
        );
        return xanModRwMatchClauses(tail(cls), curMod, ldefs, ltyps, impenv, mods, tparams, bnd, cons(cl1, acc));
      })());
    }
  }
}

/** Rewrite all test and body expressions in cond clauses within module scope. */
function xanModRwCondClauses(cls, curMod, ldefs, ltyps, impenv, mods, tparams, bnd, acc) {
  if ((cls === null)) {
    return cons(true, reverse(acc));
  } else {
    const cl = head(cls);
    if ((!(pairp(cl) && al_truthy(xanProperListP(cl))))) {
      return cons(null, "Module error: malformed cond clause");
    } else {
      return xanLetOk((e1(xanModRwExprList(cl, curMod, ldefs, ltyps, impenv, mods, tparams, bnd, null)))(), xanModRwCondClauses(tail(cls), curMod, ldefs, ltyps, impenv, mods, tparams, bnd, cons(e1, acc)));
    }
  }
}

/** Rewrite case branch bodies while keeping literal dispatch keys untouched. */
function xanModRwCaseClauses(cls, curMod, ldefs, ltyps, impenv, mods, tparams, bnd, acc) {
  if ((cls === null)) {
    return cons(true, reverse(acc));
  } else {
    const cl = head(cls);
    if ((!(pairp(cl) && al_truthy(xanProperListP(cl)) && pairp(tail(cl))))) {
      return cons(null, "Module error: malformed case clause");
    } else {
      return xanLetOk((e1(xanModRwExprList(tail(cl), curMod, ldefs, ltyps, impenv, mods, tparams, bnd, null)))(), xanModRwCaseClauses(tail(cls), curMod, ldefs, ltyps, impenv, mods, tparams, bnd, cons(cons(head(cl), e1), acc)));
    }
  }
}

/** Rewrite an expression in module or top-level scope, resolving qualified/imported names and rejecting builtin shadowing. */
function xanModRwExpr(expr, curMod, ldefs, ltyps, impenv, mods, tparams, bnd) {
  if (symbolp(expr)) {
    return xanModRewriteSym(expr, curMod, ldefs, ((curMod === null) ? new Map() : ltyps), impenv, mods, bnd);
  } else if ((!pairp(expr))) {
    return cons(true, expr);
  } else if ((!al_truthy(xanProperListP(expr)))) {
    return cons(true, expr);
  } else {
    const hd = head(expr);
    if ((al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")) || al_eq(hd, sym("__xan_float")))) {
      return cons(true, expr);
    } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*")))) {
      if (((xanProperListLen(expr) < 3n) || (!al_truthy(xanProperListP(head(tail(expr))))))) {
        return xanErrCat("Module error: malformed ", String(hd));
      } else {
        return xanLetOk((br(xanModRwLetBinds(head(tail(expr)), curMod, ldefs, ltyps, impenv, mods, tparams, bnd, bnd, al_eq(hd, sym("let*")), null)))(bd(xanModRwExprList(tail(tail(expr)), curMod, ldefs, ltyps, impenv, mods, tparams, tail(br), null))), cons(true, cons(hd, cons(head(br), bd))));
      }
    } else if (((al_eq(hd, sym("bind")) || al_eq(hd, sym("mv-let"))) && (!bnd.has(hd)))) {
      if ((xanProperListLen(expr) < 4n)) {
        return xanErrCat("Module error: malformed ", String(hd));
      } else {
        return xanLetOk((bv(xanParseBindSpecs(head(tail(expr)), ("module " + String(hd)))))(
          bs1(xanModRwTypedSpecs(al_at(bv, 1n), curMod, ltyps, impenv, mods, tparams, null)),
          p1(xanModRwExpr(nth(2n, expr), curMod, ldefs, ltyps, impenv, mods, tparams, bnd)),
          bd(xanModRwExprList(tail(tail(tail(expr))), curMod, ldefs, ltyps, impenv, mods, tparams, xanModBindSyms(al_at(bv, 0n), bnd), null))
        ), cons(true, cons(hd, cons(bs1, cons(p1, bd)))));
      }
    } else if ((al_eq(hd, sym("lambda")) && (!bnd.has(hd)))) {
      return xanLetOk((lv(xanSplitLambda(expr, "module lambda")))(
        ps1(xanModRwTypedSpecs(al_at(lv, 1n), curMod, ltyps, impenv, mods, tparams, null)),
        rps(
          (
            al_truthy(al_at(lv, 6n))
              ? (() => {
                const rsp = al_at(lv, 7n);
                if (al_truthy(al_at(rsp, 1n))) {
                  return xanLetOk((rtr(xanModRwType(al_at(rsp, 2n), curMod, ltyps, impenv, mods, tparams)))(), cons(true, append(ps1, [sym("&rest"), [al_at(rsp, 0n), rtr]])));
                } else {
                  return cons(true, append(ps1, [sym("&rest"), al_at(rsp, 0n)]));
                }
              })()
              : cons(true, ps1)
          )
        ),
        rr(
          (
            al_truthy(al_at(lv, 3n))
              ? xanModRwType(al_at(lv, 4n), curMod, ltyps, impenv, mods, tparams)
              : cons(true, null)
          )
        ),
        bd(xanModRwExprList(al_at(lv, 5n), curMod, ldefs, ltyps, impenv, mods, tparams, xanModBindSyms(al_at(lv, 0n), bnd), null))
      ), (() => {
        const tail_2 = (al_truthy(al_at(lv, 3n)) ? cons(sym("->"), cons(rr, bd)) : bd);
        return cons(true, cons(sym("lambda"), cons(rps, tail_2)));
      })());
    } else if (al_eq(hd, sym("cond"))) {
      return xanLetOk((c1(xanModRwCondClauses(tail(expr), curMod, ldefs, ltyps, impenv, mods, tparams, bnd, null)))(), cons(true, cons(sym("cond"), c1)));
    } else if (al_eq(hd, sym("case"))) {
      if ((xanProperListLen(expr) < 2n)) {
        return cons(null, "Module error: malformed case");
      } else {
        return xanLetOk((s1(xanModRwExpr(head(tail(expr)), curMod, ldefs, ltyps, impenv, mods, tparams, bnd)))(c1(xanModRwCaseClauses(tail(tail(expr)), curMod, ldefs, ltyps, impenv, mods, tparams, bnd, null))), cons(true, cons(sym("case"), cons(s1, c1))));
      }
    } else if (al_eq(hd, sym("match"))) {
      if ((xanProperListLen(expr) < 2n)) {
        return cons(null, "Module error: malformed match");
      } else {
        return xanLetOk((s1(xanModRwExpr(head(tail(expr)), curMod, ldefs, ltyps, impenv, mods, tparams, bnd)))(c1(xanModRwMatchClauses(tail(tail(expr)), curMod, ldefs, ltyps, impenv, mods, tparams, bnd, null))), cons(true, cons(sym("match"), cons(s1, c1))));
      }
    } else {
      const hs = stringDowncase(String(hd));
      const shadowRes = (
        al_truthy(xanReservedOpP(hd))
          ? (
            (al_bool((!(curMod === null))) && al_bool(ldefs.has(hs))) ||
            al_bool((al_at(impenv, 0n)).has(hs))
          )
          : null
      );
      if (al_truthy(shadowRes)) {
        return cons(null, ("Module error: cannot shadow builtin/special op '" + hs + "'"));
      } else {
        return xanLetOk((h1(
          (
            al_truthy(xanReservedOpP(hd))
              ? cons(true, hd)
              : xanModRewriteSym(hd, curMod, ldefs, ((curMod === null) ? new Map() : ltyps), impenv, mods, bnd)
          )
        ))(a1(xanModRwExprList(tail(expr), curMod, ldefs, ltyps, impenv, mods, tparams, bnd, null))), cons(true, cons(h1, a1)));
      }
    }
  }
}

/** Insert a list of bound local variable symbols into a lexical binder set. */
function xanModBindSyms(syms, bnd) {
  if ((syms === null)) {
    return bnd;
  } else {
    return xanModBindSyms(tail(syms), mapPut(bnd, head(syms), true));
  }
}

/** Rewrite function parameter types and inline refinement predicates in module scope, preserving trailing &rest syntax. */
function xanModRwParams(ps, curMod, ldefs, ltyps, impenv, mods, tparams, bnd, acc) {
  if ((ps === null)) {
    return cons(true, cons(reverse(acc), bnd));
  } else if ((!pairp(ps))) {
    return cons(null, "Module error: malformed parameter list");
  } else {
    const p = head(ps);
    if (al_truthy(xanRestKwP(p))) {
      if (((tail(ps) === null) || (!pairp(tail(ps))) || (!(tail(tail(ps)) === null)))) {
        return cons(null, "Module error: malformed &rest parameter");
      } else {
        const rp = head(tail(ps));
        if ((symbolp(rp) && (!(rp === null)) && (!(al_eq(rp, true))) && (!al_truthy(xanRestKwP(rp))))) {
          return cons(true, cons(reverse(cons(rp, cons(p, acc))), mapPut(bnd, rp, true)));
        } else if ((pairp(rp) &&
          (xanProperListLen(rp) === 2n) &&
          symbolp(head(rp)) &&
          (!(head(rp) === null)) &&
          (!(al_eq(head(rp), true))) &&
          (!al_truthy(xanRestKwP(head(rp)))))) {
          return xanLetOk((tr(xanModRwType(head(tail(rp)), curMod, ltyps, impenv, mods, tparams)))(), cons(true, cons(reverse(cons([head(rp), tr], cons(p, acc))), mapPut(bnd, head(rp), true))));
        } else if ((pairp(rp) &&
          (xanProperListLen(rp) === 3n) &&
          symbolp(head(rp)) &&
          (!(head(rp) === null)) &&
          (!(al_eq(head(rp), true))) &&
          (!al_truthy(xanRestKwP(head(rp)))))) {
          return xanLetOk((tr(xanModRwType(head(tail(rp)), curMod, ltyps, impenv, mods, tparams)))(), (() => {
            const nbnd = mapPut(bnd, head(rp), true);
            return xanLetOk((pr(xanModRwExpr(nth(2n, rp), curMod, ldefs, ltyps, impenv, mods, tparams, nbnd)))(), cons(true, cons(reverse(cons([head(rp), tr, pr], cons(p, acc))), nbnd)));
          })());
        } else {
          return cons(null, "Module error: malformed &rest parameter");
        }
      }
    } else if (symbolp(p)) {
      return xanModRwParams(tail(ps), curMod, ldefs, ltyps, impenv, mods, tparams, mapPut(bnd, p, true), cons(p, acc));
    } else if ((pairp(p) && (xanProperListLen(p) === 2n) && symbolp(head(p)))) {
      return xanLetOk((tr(xanModRwType(head(tail(p)), curMod, ltyps, impenv, mods, tparams)))(), xanModRwParams(tail(ps), curMod, ldefs, ltyps, impenv, mods, tparams, mapPut(bnd, head(p), true), cons([head(p), tr], acc)));
    } else if ((pairp(p) && (xanProperListLen(p) === 3n) && symbolp(head(p)))) {
      return xanLetOk((tr(xanModRwType(head(tail(p)), curMod, ltyps, impenv, mods, tparams)))(), (() => {
        const nbnd = mapPut(bnd, head(p), true);
        return xanLetOk((pr(xanModRwExpr(nth(2n, p), curMod, ldefs, ltyps, impenv, mods, tparams, nbnd)))(), xanModRwParams(tail(ps), curMod, ldefs, ltyps, impenv, mods, tparams, nbnd, cons([head(p), tr, pr], acc)));
      })());
    } else {
      return cons(null, "Module error: malformed parameter");
    }
  }
}

/** Rewrite field type expressions in a struct declaration during module flattening. */
function xanModRwStructFields(fs, curMod, ltyps, impenv, mods, tparams, acc) {
  if ((fs === null)) {
    return cons(true, reverse(acc));
  } else {
    const f = head(fs);
    if ((pairp(f) && (xanProperListLen(f) === 2n) && symbolp(head(f)))) {
      return xanLetOk((tr(xanModRwType(head(tail(f)), curMod, ltyps, impenv, mods, tparams)))(), xanModRwStructFields(tail(fs), curMod, ltyps, impenv, mods, tparams, cons([head(f), tr], acc)));
    } else {
      return xanModRwStructFields(tail(fs), curMod, ltyps, impenv, mods, tparams, cons(f, acc));
    }
  }
}

/** Qualify ADT variant names and rewrite variant field types during module flattening. */
function xanModRwDataVars(vs, curMod, ltyps, impenv, mods, tparams, acc) {
  if ((vs === null)) {
    return cons(true, reverse(acc));
  } else {
    const v = head(vs);
    if (symbolp(v)) {
      const nv = ((curMod === null) ? v : xanModQualSym(curMod, stringDowncase(String(v))));
      return xanModRwDataVars(tail(vs), curMod, ltyps, impenv, mods, tparams, cons(nv, acc));
    } else if ((pairp(v) && al_truthy(xanProperListP(v)) && symbolp(head(v)))) {
      const nv = ((curMod === null) ? head(v) : xanModQualSym(curMod, stringDowncase(String(head(v)))));
      return xanLetOk((fr(xanModRwStructFields(tail(v), curMod, ltyps, impenv, mods, tparams, null)))(), xanModRwDataVars(tail(vs), curMod, ltyps, impenv, mods, tparams, cons(cons(nv, fr), acc)));
    } else {
      return cons(null, "Module error: malformed data variant");
    }
  }
}

/** Check whether a symbol is a type name or type constructor to disambiguate return refinements from parameterized types. */
function xanModIsTypeHeadP(sym_2, curMod, ltyps, impenv, mods) {
  if ((!symbolp(sym_2))) {
    return null;
  } else {
    const s = stringDowncase(String(sym_2));
    return al_or(
      xanKnownPrimTypeP(sym_2),
      () => (
        al_equal(s, "fn")
          ? true
          : (
            al_equal(s, "function")
              ? true
              : (
                al_equal(s, "values")
                  ? true
                  : (
                    al_equal(s, "struct")
                      ? true
                      : (
                        al_equal(s, "?")
                          ? true
                          : (
                            al_equal(s, "tuple")
                              ? true
                              : (
                                al_equal(s, "future")
                                  ? true
                                  : (
                                    ltyps.has(s)
                                      ? true
                                      : al_or(
                                        (
                                          (al_at(impenv, 4n)).has(s)
                                            ? (() => {
                                              const orig = (al_at(impenv, 4n)).get(s);
                                              return (pairp(orig) && al_bool((al_at(mods.get(head(orig)), 2n)).has(tail(orig))));
                                            })()
                                            : null
                                        ),
                                        () => (() => {
                                          const sl = xanLastSlashLoop(s, 0n, -1n);
                                          if ((sl >= 0n)) {
                                            const pfx = al_sub(s, 0n, sl);
                                            const nm = al_sub(s, al_wrap((sl + 1n)), al_len(s));
                                            const amap = al_at(impenv, 2n);
                                            const iset = al_at(impenv, 3n);
                                            const tgt = (amap.has(pfx) ? amap.get(pfx) : (iset.has(pfx) ? pfx : null));
                                            return (al_bool((!(tgt === null))) && al_bool((al_at(mods.get(tgt), 2n)).has(nm)));
                                          } else {
                                            return null;
                                          }
                                        })()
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

/** Check whether a flattened mod__type string names a declared module type. */
function xanModIsTypeQualP(qstr, mods) {
  const du = xanFindLastDunderLoop(qstr, 0n, al_len(qstr), -1n);
  if ((du < 0n)) {
    return null;
  } else {
    const mn = al_sub(qstr, 0n, du);
    const tn = al_sub(qstr, al_wrap((du + 2n)), al_len(qstr));
    return (al_bool(mods.has(mn)) && al_bool((al_at(mods.get(mn), 2n)).has(tn)));
  }
}

/**
 * Explicit-stack walk checking whether an expression contains an unquoted value reference to 'result',
 * skipping declared type heads like (Result i64 str) so ADT/type names named Result are not confused with 'result'.
 */
function xanRetMentionsResultLoop(stk, curMod, ltyps, impenv, mods) {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (symbolp(e)) {
      if (al_equal(stringDowncase(String(e)), "result")) {
        return true;
      } else {
        return xanRetMentionsResultLoop(rem, curMod, ltyps, impenv, mods);
      }
    } else if (pairp(e)) {
      const hd = head(e);
      if ((symbolp(hd) &&
        (al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")) || al_eq(hd, sym("__xan_float"))))) {
        return xanRetMentionsResultLoop(rem, curMod, ltyps, impenv, mods);
      } else if ((symbolp(hd) && al_truthy(xanModIsTypeHeadP(hd, curMod, ltyps, impenv, mods)))) {
        return xanRetMentionsResultLoop(cons(tail(e), rem), curMod, ltyps, impenv, mods);
      } else {
        return xanRetMentionsResultLoop(cons(hd, cons(tail(e), rem)), curMod, ltyps, impenv, mods);
      }
    } else {
      return xanRetMentionsResultLoop(rem, curMod, ltyps, impenv, mods);
    }
  }
}

/** Detect whether a return-annotation subform mentions 'result' as a value, distinguishing refinements from type args. */
function xanRetMentionsResultP(expr, curMod, ltyps, impenv, mods) {
  return xanRetMentionsResultLoop([expr], curMod, ltyps, impenv, mods);
}

/** Check whether every member of an (or ...) subform looks like a type expression rather than a boolean predicate in module scope. */
function xanModOrMembersTypeP(xs, curMod, ltyps, impenv, mods, tparams) {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    const m = head(xs);
    return (
      al_truthy(((m === null) ? true : (symbolp(m) ? (tparams.has(m) ? true : xanModIsTypeHeadP(m, curMod, ltyps, impenv, mods)) : ((pairp(m) && al_truthy(xanProperListP(m)) && symbolp(head(m))) ? (
        al_equal(stringDowncase(String(head(m))), "or")
          ? xanModOrTypeP(m, curMod, ltyps, impenv, mods, tparams)
          : xanModIsTypeHeadP(head(m), curMod, ltyps, impenv, mods)
      ) : null))))
        ? xanModOrMembersTypeP(tail(xs), curMod, ltyps, impenv, mods, tparams)
        : null
    );
  } else {
    return null;
  }
}

/** Return true if expr is a type-shaped (or T1 T2 ...) union rather than a boolean predicate expression. */
function xanModOrTypeP(expr, curMod, ltyps, impenv, mods, tparams) {
  return (
    pairp(expr)
      ? (
        al_truthy(xanProperListP(expr))
          ? (
            (xanProperListLen(expr) >= 3n)
              ? (
                symbolp(head(expr))
                  ? (
                    al_equal(stringDowncase(String(head(expr))), "or")
                      ? xanModOrMembersTypeP(tail(expr), curMod, ltyps, impenv, mods, tparams)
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

/** Rewrite a return type or inline refined return spec (with 'result bound) during module flattening. */
function xanModRwRetSpec(spec, curMod, ldefs, ltyps, impenv, mods, tparams, bnd) {
  if ((pairp(spec) &&
    (xanProperListLen(spec) === 2n) &&
    pairp(head(tail(spec))) &&
    (!(symbolp(head(spec)) &&
      al_truthy((() => {
        const s0 = stringDowncase(String(head(spec)));
        return (
          al_equal(s0, "?") ||
          (
            al_equal(s0, "or") ||
            (
              al_equal(s0, "tuple") ||
              (al_equal(s0, "values") || (al_equal(s0, "fn") || al_equal(s0, "struct")))
            )
          )
        );
      })()))) &&
    (!(symbolp(head(spec)) &&
      al_truthy((() => {
        const s0 = stringDowncase(String(head(spec)));
        return (
          al_equal(s0, "list")
            ? true
            : (
              al_equal(s0, "vec")
                ? true
                : (
                  al_equal(s0, "pvec")
                    ? true
                    : (
                      al_equal(s0, "!vec")
                        ? true
                        : (
                          al_equal(s0, "future")
                            ? true
                            : (
                              al_equal(s0, "pid")
                                ? true
                                : (
                                  (!al_truthy(xanKnownPrimTypeP(head(spec))))
                                    ? xanModIsTypeHeadP(head(spec), curMod, ltyps, impenv, mods)
                                    : null
                                )
                            )
                        )
                    )
                )
            )
        );
      })()) &&
      al_truthy(xanModOrTypeP(head(tail(spec)), curMod, ltyps, impenv, mods, tparams)) &&
      (!(al_truthy(xanRetMentionsResultP(head(tail(spec)), curMod, ltyps, impenv, mods)))))) &&
    (al_truthy(xanRetMentionsResultP(head(tail(spec)), curMod, ltyps, impenv, mods)) ||
      (!(al_truthy(xanModIsTypeHeadP(head(head(tail(spec))), curMod, ltyps, impenv, mods))))))) {
    return xanLetOk((tr(xanModRwType(head(spec), curMod, ltyps, impenv, mods, tparams)))(er(xanModRwExpr(head(tail(spec)), curMod, ldefs, ltyps, impenv, mods, tparams, mapPut(bnd, sym("result"), true)))), cons(true, [tr, er]));
  } else {
    return xanModRwType(spec, curMod, ltyps, impenv, mods, tparams);
  }
}

/** Rewrite leading requires/ensures/decreases contract clauses and body expressions in module scope. */
function xanModRwClausesAndBody(rest, curMod, ldefs, ltyps, impenv, mods, tparams, bnd, acc) {
  if ((rest === null)) {
    return cons(true, reverse(acc));
  } else {
    const f = head(rest);
    if ((pairp(f) &&
      al_truthy(xanProperListP(f)) &&
      symbolp(head(f)) &&
      (al_eq(head(f), sym("requires")) ||
        al_eq(head(f), sym("ensures")) ||
        al_eq(head(f), sym("decreases"))))) {
      const ebnd = (al_eq(head(f), sym("ensures")) ? mapPut(bnd, sym("result"), true) : bnd);
      return xanLetOk((er(xanModRwExprList(tail(f), curMod, ldefs, ltyps, impenv, mods, tparams, ebnd, null)))(), xanModRwClausesAndBody(tail(rest), curMod, ldefs, ltyps, impenv, mods, tparams, bnd, cons(cons(head(f), er), acc)));
    } else {
      return xanLetOk((br(xanModRwExprList(rest, curMod, ldefs, ltyps, impenv, mods, tparams, bnd, null)))(), cons(true, xanRevAppend(acc, br)));
    }
  }
}

/** Flatten one top-level or module-body declaration (def, struct, data, law) into qualified top-level form. */
function xanModRwForm(f, curMod, ldefs, ltyps, impenv, mods) {
  if (((!pairp(f)) || (!al_truthy(xanProperListP(f))) || (!symbolp(head(f))))) {
    return cons(true, [f]);
  } else {
    const hd = head(f);
    if ((al_eq(hd, sym("import")) || al_eq(hd, sym("export")))) {
      return cons(true, null);
    } else if (al_truthy(xanDefHeadP(hd))) {
      const hdr = (pairp(tail(f)) ? xanParseDefHeader(head(tail(f))) : null);
      if (((xanProperListLen(f) < 4n) || (hdr === null) || (!(al_truthy(xanProperListP(nth(2n, f))))))) {
        return cons(null, "Module error: malformed def/defun form");
      } else {
        const nm = head(hdr);
        const rawPs = tail(hdr);
        const nnm = ((curMod === null) ? nm : xanModQualSym(curMod, stringDowncase(String(nm))));
        const nhdr = ((rawPs === null) ? nnm : cons(nnm, rawPs));
        const ps = nth(2n, f);
        return xanLetOk((sp(xanSplitDefParams(rawPs, ("def " + String(nm)))))(), (() => {
          const tpSet = xanModBindSyms(head(sp), new Map());
          return xanLetOk((pr(xanModRwParams(ps, curMod, ldefs, ltyps, impenv, mods, tpSet, new Map(), null)))(), (() => {
            const ps1 = head(pr);
            const bnd = tail(pr);
            const rest0 = tail(tail(tail(f)));
            const hasRet = (pairp(rest0) ? (al_truthy(xanArrowSymP(head(rest0))) ? pairp(tail(rest0)) : null) : null);
            return xanLetOk((rr(
              (
                al_truthy(hasRet)
                  ? xanModRwRetSpec(head(tail(rest0)), curMod, ldefs, ltyps, impenv, mods, tpSet, bnd)
                  : cons(true, null)
              )
            ))(), (() => {
              const rest1 = (al_truthy(hasRet) ? tail(tail(rest0)) : rest0);
              const hasCap = (pairp(rest1) ? (al_truthy(xanCapFormP(head(rest1))) ? pairp(tail(rest1)) : null) : null);
              const capTok = (al_truthy(hasCap) ? head(rest1) : null);
              const rest2 = (al_truthy(hasCap) ? tail(rest1) : rest1);
              return xanLetOk((br(xanModRwClausesAndBody(rest2, curMod, ldefs, ltyps, impenv, mods, tpSet, bnd, null)))(), (() => {
                const tail1 = (al_truthy(hasCap) ? cons(capTok, br) : br);
                const tail2 = (al_truthy(hasRet) ? cons(sym("->"), cons(rr, tail1)) : tail1);
                return cons(true, [cons(hd, cons(nhdr, cons(ps1, tail2)))]);
              })());
            })());
          })());
        })());
      }
    } else if (al_eq(hd, sym("type"))) {
      const hdr = ((xanProperListLen(f) === 3n) ? xanParseTypeHeader(head(tail(f))) : null);
      if ((hdr === null)) {
        return cons(null, "Module error: malformed type alias");
      } else {
        const tn = head(hdr);
        const ntn = ((curMod === null) ? tn : xanModQualSym(curMod, stringDowncase(String(tn))));
        const tps = tail(hdr);
        const nhdr = ((tps === null) ? ntn : cons(ntn, tps));
        const tpSet = xanModBindSyms(tps, new Map());
        return xanLetOk((_tchk(xanValidateTparams(tps, ("type " + String(tn)))))(tr(xanModRwType(nth(2n, f), curMod, ltyps, impenv, mods, tpSet))), cons(true, [[sym("type"), nhdr, tr]]));
      }
    } else if ((al_eq(hd, sym("struct")) || al_eq(hd, sym("defstruct")))) {
      const hdr = (pairp(tail(f)) ? xanParseTypeHeader(head(tail(f))) : null);
      if ((hdr === null)) {
        return cons(null, "Module error: malformed struct");
      } else {
        const tn = head(hdr);
        const ntn = ((curMod === null) ? tn : xanModQualSym(curMod, stringDowncase(String(tn))));
        const tps = tail(hdr);
        const nhdr = ((tps === null) ? ntn : cons(ntn, tps));
        const tpSet = xanModBindSyms(tps, new Map());
        return xanLetOk((_tchk(xanValidateTparams(tps, ("struct " + String(tn)))))(fr(xanModRwStructFields(tail(tail(f)), curMod, ltyps, impenv, mods, tpSet, null))), cons(true, [cons(hd, cons(nhdr, fr))]));
      }
    } else if (al_eq(hd, sym("data"))) {
      const hdr = (pairp(tail(f)) ? xanParseTypeHeader(head(tail(f))) : null);
      if ((hdr === null)) {
        return cons(null, "Module error: malformed data");
      } else {
        const tn = head(hdr);
        const ntn = ((curMod === null) ? tn : xanModQualSym(curMod, stringDowncase(String(tn))));
        const tps = tail(hdr);
        const nhdr = ((tps === null) ? ntn : cons(ntn, tps));
        const tpSet = xanModBindSyms(tps, new Map());
        return xanLetOk((_tchk(xanValidateTparams(tps, ("data " + String(tn)))))(vr(xanModRwDataVars(tail(tail(f)), curMod, ltyps, impenv, mods, tpSet, null))), cons(true, [cons(sym("data"), cons(nhdr, vr))]));
      }
    } else if ((al_eq(hd, sym("law")) || al_eq(hd, sym("bidi-law")) || al_eq(hd, sym("verify-theorem")))) {
      if ((!al_truthy(xanLawFormValidP(f)))) {
        return cons(null, "Module error: malformed law form");
      } else {
        const lnm = head(tail(f));
        const nlnm = ((curMod === null) ? lnm : xanModQualSym(curMod, stringDowncase(String(lnm))));
        const lvars = nth(2n, f);
        return xanLetOk((_vchk(xanCheckUniqueSyms(lvars, new Map(), ("law " + String(nlnm)))))(), (() => {
          const lbnd = xanModBindSyms(lvars, new Map());
          return xanLetOk((lr(xanModRwExpr(nth(3n, f), curMod, ldefs, ltyps, impenv, mods, new Map(), lbnd)))(rr(xanModRwExpr(nth(4n, f), curMod, ldefs, ltyps, impenv, mods, new Map(), lbnd))), cons(true, [[hd, nlnm, lvars, lr, rr]]));
        })());
      }
    } else {
      return xanLetOk((er(xanModRwExpr(f, curMod, ldefs, ltyps, impenv, mods, new Map(), new Map())))(), cons(true, [er]));
    }
  }
}

/** Flatten a list of module or top-level forms into a single flat form stream. */
function xanModRwFormList(fs, curMod, ldefs, ltyps, impenv, mods, acc) {
  if ((fs === null)) {
    return cons(true, reverse(acc));
  } else {
    return xanLetOk((r(xanModRwForm(head(fs), curMod, ldefs, ltyps, impenv, mods)))(), xanModRwFormList(tail(fs), curMod, ldefs, ltyps, impenv, mods, xanRevAppend(r, acc)));
  }
}

/** Collect and scan all module declarations, top-level imports, and top-level forms before flattening. */
function xanModCollectAll(forms, mods, modOrder, topImps, topForms) {
  if ((forms === null)) {
    return cons(true, [mods, reverse(modOrder), reverse(topImps), reverse(topForms)]);
  } else {
    const f = head(forms);
    if ((pairp(f) && al_truthy(xanProperListP(f)) && al_eq(head(f), sym("module")))) {
      if (((xanProperListLen(f) < 2n) || (!symbolp(head(tail(f)))))) {
        return cons(null, "Module error: malformed module declaration");
      } else {
        const mname = stringDowncase(String(head(tail(f))));
        if ((!al_truthy(xanModValidNameP(mname)))) {
          return cons(null, ("Module error: invalid module name '" + mname + "'"));
        } else if (mods.has(mname)) {
          return cons(null, ("Module error: duplicate module '" + mname + "'"));
        } else {
          return xanLetOk((mv(xanModScanBody(tail(tail(f)), mname, null, new Map(), new Map(), new Map(), new Map(), null)))(vr(xanModVerifyExports(al_at(mv, 0n), al_at(mv, 1n), al_at(mv, 2n), mname))), (() => {
            const expset = xanModListToStrSet(al_at(mv, 0n), new Map());
            const rec = [al_at(mv, 0n), al_at(mv, 1n), al_at(mv, 2n), al_at(mv, 3n), al_at(mv, 4n), expset, tail(tail(f))];
            return xanModCollectAll(tail(forms), mapPut(mods, mname, rec), cons(mname, modOrder), topImps, topForms);
          })());
        }
      }
    } else if ((pairp(f) && al_truthy(xanProperListP(f)) && al_eq(head(f), sym("import")))) {
      if (((tail(f) === null) ||
        (!symbolp(head(tail(f)))) ||
        (!al_truthy(xanModValidNameP(stringDowncase(String(head(tail(f))))))))) {
        return cons(null, "Module error: invalid top-level import");
      } else {
        return xanModCollectAll(tail(forms), mods, modOrder, cons(f, topImps), topForms);
      }
    } else {
      return xanModCollectAll(tail(forms), mods, modOrder, topImps, cons(f, topForms));
    }
  }
}

/** Run DFS cycle detection across all declared modules to reject circular imports. */
function xanModCheckCycles(morder, mods, visited) {
  if ((morder === null)) {
    return cons(true, null);
  } else {
    return xanLetOk((r(xanModCycleDfs(head(morder), mods, new Map(), visited)))(), xanModCheckCycles(tail(morder), mods, r));
  }
}

/** Flatten every module's body in declaration order using its resolved import environment. */
function xanModFlattenMods(morder, mods, acc) {
  if ((morder === null)) {
    return cons(true, reverse(acc));
  } else {
    const mn = head(morder);
    const minfo = mods.get(mn);
    return xanLetOk((ier(xanModBuildImpenv(al_at(minfo, 4n), mn, mods, new Map(), new Map(), new Map(), new Map(), new Map())))(fr(xanModRwFormList(al_at(minfo, 6n), mn, al_at(minfo, 1n), al_at(minfo, 2n), ier, mods, null))), xanModFlattenMods(tail(morder), mods, xanRevAppend(fr, acc)));
  }
}

/** Collect top-level struct, data, and type alias names so top-level return specs recognize local type heads. */
function xanModCollectTopTyps(forms, acc) {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      al_truthy(xanProperListP(f)) &&
      pairp(tail(f)) &&
      symbolp(head(f)) &&
      (al_eq(head(f), sym("struct")) ||
        al_eq(head(f), sym("defstruct")) ||
        al_eq(head(f), sym("data")) ||
        al_eq(head(f), sym("type"))))) {
      const hdr = xanParseTypeHeader(head(tail(f)));
      if ((hdr === null)) {
        return xanModCollectTopTyps(tail(forms), acc);
      } else {
        return xanModCollectTopTyps(tail(forms), mapPut(acc, stringDowncase(String(head(hdr))), true));
      }
    } else {
      return xanModCollectTopTyps(tail(forms), acc);
    }
  }
}

/** Collect top-level def/defun/def-/defun-local names so top-level value definitions are not hijacked by unqualified imports. */
function xanModCollectTopDefs(forms, acc) {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      al_truthy(xanProperListP(f)) &&
      pairp(tail(f)) &&
      symbolp(head(f)) &&
      al_truthy(xanDefHeadP(head(f))))) {
      const hdr = xanParseDefHeader(head(tail(f)));
      if ((hdr === null)) {
        return xanModCollectTopDefs(tail(forms), acc);
      } else {
        return xanModCollectTopDefs(tail(forms), mapPut(acc, stringDowncase(String(head(hdr))), true));
      }
    } else {
      return xanModCollectTopDefs(tail(forms), acc);
    }
  }
}

/** Validate exports, imports, and acyclic module dependencies and flatten all modules into top-level forms. */
function xanFlattenModules(forms) {
  if ((!al_truthy(xanModHasFormsP(forms)))) {
    return cons(true, forms);
  } else {
    return xanLetOk((cv(xanModCollectAll(forms, new Map(), null, null, null)))(), (() => {
      const mods = al_at(cv, 0n);
      const morder = al_at(cv, 1n);
      const topImps = al_at(cv, 2n);
      const topForms = al_at(cv, 3n);
      const topDefs = xanModCollectTopDefs(topForms, new Map());
      const topTyps = xanModCollectTopTyps(topForms, new Map());
      return xanLetOk((cycr(xanModCheckCycles(morder, mods, new Map())))(), xanLetOk((mr(xanModFlattenMods(morder, mods, null)))(
        tier(xanModBuildImpenv(topImps, null, mods, new Map(), new Map(), new Map(), new Map(), new Map())),
        tfr(xanModRwFormList(topForms, null, topDefs, topTyps, tier, mods, null))
      ), cons(true, xanAppendFast(mr, tfr))));
    })());
  }
}

/**
 * Built-in ->> (thread-last) macro expansion (hygienic, runs after module flattening)
 * Reject special forms, keywords, and booleans as step heads inside ->> pipelines.
 */
function xanThreadBadHeadP(hn) {
  return (
    al_equal(hn, "quote") ||
    (
      al_equal(hn, "__xa_vec_lit") ||
      (
        al_equal(hn, "__xan_float") ||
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
                                                                      (
                                                                        al_equal(hn, "future") ||
                                                                        (
                                                                          al_equal(hn, "map") ||
                                                                          (
                                                                            al_equal(hn, "->>") ||
                                                                            (
                                                                              al_equal(hn, "quasiquote") ||
                                                                              (
                                                                                al_equal(hn, "unquote") ||
                                                                                (
                                                                                  al_equal(hn, "unquote-splicing") ||
                                                                                  (
                                                                                    al_equal(hn, "defmacro") ||
                                                                                    (
                                                                                      al_equal(hn, "requires") ||
                                                                                      (
                                                                                        al_equal(hn, "ensures") ||
                                                                                        (
                                                                                          al_equal(hn, "decreases") ||
                                                                                          (
                                                                                            al_equal(hn, "law") ||
                                                                                            (
                                                                                              al_equal(hn, "bidi-law") ||
                                                                                              (al_equal(hn, "verify-theorem") || (al_equal(hn, "nil") || al_equal(hn, "t")))
                                                                                            )
                                                                                          )
                                                                                        )
                                                                                      )
                                                                                    )
                                                                                  )
                                                                                )
                                                                              )
                                                                            )
                                                                          )
                                                                        )
                                                                      )
                                                                    )
                                                                  )
                                                                )
                                                              )
                                                            )
                                                          )
                                                        )
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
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

/** Fast-path scan checking whether any form in the AST mentions the ->> thread-last macro. */
function xanHasThreadLoop(stk) {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (al_eq(e, sym("->>"))) {
      return true;
    } else if (pairp(e)) {
      return xanHasThreadLoop(cons(head(e), cons(tail(e), rem)));
    } else if (vecp(e)) {
      return xanHasThreadLoop(cons(xanVecToList(e), rem));
    } else {
      return xanHasThreadLoop(rem);
    }
  }
}

/** Collect all existing lowercase symbol names in the program so ->> generates collision-free __th_N binders. */
function xanThreadUsedLoop(stk, used) {
  if ((stk === null)) {
    return used;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (symbolp(e)) {
      return xanThreadUsedLoop(rem, mapPut(used, stringDowncase(String(e)), true));
    } else if (pairp(e)) {
      return xanThreadUsedLoop(cons(head(e), cons(tail(e), rem)), used);
    } else if (vecp(e)) {
      return xanThreadUsedLoop(cons(xanVecToList(e), rem), used);
    } else {
      return xanThreadUsedLoop(rem, used);
    }
  }
}

/** Allocate the next fresh hygienic __th_N temporary symbol not present in the source AST. */
function xanThreadFresh(n, used) {
  const nm = ("__th_" + String(n));
  if (used.has(nm)) {
    return xanThreadFresh(al_wrap((n + 1n)), used);
  } else {
    return [stringToSymbol(nm), al_wrap((n + 1n)), mapPut(used, nm, true)];
  }
}

/** Thread a temporary variable into the final argument position of one ->> pipeline step. */
function xanThreadApplyStep(st, tsym) {
  if (symbolp(st)) {
    if (((st === null) || al_eq(st, true) || al_truthy(xanThreadBadHeadP(stringDowncase(String(st)))))) {
      return xanErrCat("Invalid ->> step: ", formatSexp(st));
    } else {
      return cons(true, [st, tsym]);
    }
  } else if ((pairp(st) && al_truthy(xanProperListP(st)))) {
    const shd = head(st);
    if ((symbolp(shd) &&
      (!(shd === null)) &&
      (!(al_eq(shd, true))) &&
      (!al_truthy(xanThreadBadHeadP(stringDowncase(String(shd))))))) {
      return cons(true, xanAppendFast(st, [tsym]));
    } else {
      return xanErrCat("Invalid ->> step: ", formatSexp(st));
    }
  } else {
    return xanErrCat("Invalid ->> step: ", formatSexp(st));
  }
}

/** Lower a multi-step ->> pipeline into a sequential let* binding chain. */
function xanThreadBuildLetstar(steps, prevSym, n, used, acc) {
  const ar = xanThreadApplyStep(head(steps), prevSym);
  if ((head(ar) === null)) {
    return [null, tail(ar), n, used];
  } else if ((tail(steps) === null)) {
    return [true, [sym("let*"), reverse(acc), tail(ar)], n, used];
  } else {
    const [nsym, n1, u1] = xanThreadFresh(n, used);
    return xanThreadBuildLetstar(tail(steps), nsym, n1, u1, cons([nsym, tail(ar)], acc));
  }
}

/** Extend the lexical binder map across a list of match sub-patterns during ->> expansion. */
function xanThreadPatBindList(ps, bnd) {
  if ((ps === null)) {
    return bnd;
  } else {
    return xanThreadPatBindList(tail(ps), xanThreadPatBind(head(ps), bnd));
  }
}

/** Record variables bound by a match pattern so shadowed ->> calls are rejected as hygiene errors. */
function xanThreadPatBind(pat, bnd) {
  if (symbolp(pat)) {
    if (((pat === null) || al_eq(pat, true) || al_eq(pat, sym("_")))) {
      return bnd;
    } else {
      return mapPut(bnd, pat, true);
    }
  } else if ((pairp(pat) && al_truthy(xanProperListP(pat)))) {
    const hd = head(pat);
    if ((al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")) || al_eq(hd, sym("__xan_float")))) {
      return bnd;
    } else {
      return xanThreadPatBindList(tail(pat), bnd);
    }
  } else {
    return bnd;
  }
}

/** Hygienically expand ->> pipelines across a list of expressions. */
function xanThreadExpandList(xs, n, used, bnd, acc) {
  if ((xs === null)) {
    return [true, reverse(acc), n, used];
  } else {
    const [ok, v, n1, u1] = xanThreadExpandExpr(head(xs), n, used, bnd);
    if ((ok === null)) {
      return [null, v, n1, u1];
    } else {
      return xanThreadExpandList(tail(xs), n1, u1, bnd, cons(v, acc));
    }
  }
}

/** Expand ->> in let/let* /par-let binding RHSes while tracking shadowed local binders. */
function xanThreadExpandBnds(bnds, n, used, evalBnd, bodyBnd, seqP, acc) {
  if ((bnds === null)) {
    return [true, reverse(acc), n, used, bodyBnd];
  } else {
    const b = head(bnds);
    const lp = (
      (pairp(b) && al_truthy(xanProperListP(b)) && (xanProperListLen(b) === 2n))
        ? xanLetLhsParts(head(b))
        : null
    );
    if ((!(lp === null))) {
      const [ok, rv, n1, u1] = xanThreadExpandExpr(head(tail(b)), n, used, evalBnd);
      if ((ok === null)) {
        return [null, rv, n1, u1, bodyBnd];
      } else {
        const nbnd = mapPut(bodyBnd, head(lp), true);
        const neval = (al_truthy(seqP) ? nbnd : evalBnd);
        return xanThreadExpandBnds(tail(bnds), n1, u1, neval, nbnd, seqP, cons([head(b), rv], acc));
      }
    } else {
      return xanThreadExpandBnds(tail(bnds), n, used, evalBnd, bodyBnd, seqP, cons(b, acc));
    }
  }
}

/** Expand ->> pipelines inside cond clause tests and bodies. */
function xanThreadExpandCond(cls, n, used, bnd, acc) {
  if ((cls === null)) {
    return [true, reverse(acc), n, used];
  } else {
    const cl = head(cls);
    if ((pairp(cl) && al_truthy(xanProperListP(cl)))) {
      const [ok, cl2, n1, u1] = xanThreadExpandList(cl, n, used, bnd, null);
      if ((ok === null)) {
        return [null, cl2, n1, u1];
      } else {
        return xanThreadExpandCond(tail(cls), n1, u1, bnd, cons(cl2, acc));
      }
    } else {
      return xanThreadExpandCond(tail(cls), n, used, bnd, cons(cl, acc));
    }
  }
}

/** Expand ->> pipelines inside case branch bodies while keeping literal keys intact. */
function xanThreadExpandCase(cls, n, used, bnd, acc) {
  if ((cls === null)) {
    return [true, reverse(acc), n, used];
  } else {
    const cl = head(cls);
    if ((pairp(cl) && al_truthy(xanProperListP(cl)))) {
      const [ok, b2, n1, u1] = xanThreadExpandList(tail(cl), n, used, bnd, null);
      if ((ok === null)) {
        return [null, b2, n1, u1];
      } else {
        return xanThreadExpandCase(tail(cls), n1, u1, bnd, cons(cons(head(cl), b2), acc));
      }
    } else {
      return xanThreadExpandCase(tail(cls), n, used, bnd, cons(cl, acc));
    }
  }
}

/** Expand ->> pipelines inside match :when guards and bodies with pattern variables shadowed. */
function xanThreadExpandMatch(cls, n, used, bnd, acc) {
  if ((cls === null)) {
    return [true, reverse(acc), n, used];
  } else {
    const cl = head(cls);
    if ((pairp(cl) && al_truthy(xanProperListP(cl)) && pairp(tail(cl)))) {
      const pat = head(cl);
      const rest = tail(cl);
      const abnd = xanThreadPatBind(pat, bnd);
      if ((al_truthy(xanWhenKwP(head(rest))) && pairp(tail(rest)) && pairp(tail(tail(rest))))) {
        const [ok, g2, n1, u1] = xanThreadExpandExpr(head(tail(rest)), n, used, abnd);
        if ((ok === null)) {
          return [null, g2, n1, u1];
        } else {
          const [ok2, b2, n2, u2] = xanThreadExpandList(tail(tail(rest)), n1, u1, abnd, null);
          if ((ok2 === null)) {
            return [null, b2, n2, u2];
          } else {
            return xanThreadExpandMatch(tail(cls), n2, u2, bnd, cons(cons(pat, cons(head(rest), cons(g2, b2))), acc));
          }
        }
      } else {
        const [ok, b2, n1, u1] = xanThreadExpandList(rest, n, used, abnd, null);
        if ((ok === null)) {
          return [null, b2, n1, u1];
        } else {
          return xanThreadExpandMatch(tail(cls), n1, u1, bnd, cons(cons(pat, b2), acc));
        }
      }
    } else {
      return xanThreadExpandMatch(tail(cls), n, used, bnd, cons(cl, acc));
    }
  }
}

/** Hygienically expand ->> pipelines within an expression, enforcing syntax and shadowing rules. */
function xanThreadExpandExpr(expr, n, used, bnd) {
  if ((!pairp(expr))) {
    return [true, expr, n, used];
  } else if ((!al_truthy(xanProperListP(expr)))) {
    if ((symbolp(head(expr)) && al_eq(head(expr), sym("->>")))) {
      return [null, "Malformed ->>: improper argument list", n, used];
    } else {
      return [true, expr, n, used];
    }
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((!symbolp(hd))) {
      return xanThreadExpandList(expr, n, used, bnd, null);
    } else if ((al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")) || al_eq(hd, sym("__xan_float")))) {
      return [true, expr, n, used];
    } else if (al_eq(hd, sym("->>"))) {
      if (bnd.has(sym("->>"))) {
        return [null, "Hygiene violation: cannot call local variable '->>' in call-head position", n, used];
      } else if ((args === null)) {
        return [null, "Syntax error: ->> requires at least 1 argument", n, used];
      } else if ((tail(args) === null)) {
        return xanThreadExpandExpr(head(args), n, used, bnd);
      } else {
        const [tsym, n1, u1] = xanThreadFresh(n, used);
        const [ok, built, n2, u2] = xanThreadBuildLetstar(tail(args), tsym, n1, u1, [[tsym, head(args)]]);
        if ((ok === null)) {
          return [null, built, n2, u2];
        } else {
          return xanThreadExpandExpr(built, n2, u2, bnd);
        }
      }
    } else if (((al_eq(hd, sym("let")) || al_eq(hd, sym("let*")) || al_eq(hd, sym("par-let"))) &&
      pairp(args) &&
      al_truthy(xanProperListP(head(args))))) {
      const [ok, b2, n1, u1, nbnd] = xanThreadExpandBnds(head(args), n, used, bnd, bnd, al_eq(hd, sym("let*")), null);
      if ((ok === null)) {
        return [null, b2, n1, u1];
      } else {
        const [ok2, bd2, n2, u2] = xanThreadExpandList(tail(args), n1, u1, nbnd, null);
        if ((ok2 === null)) {
          return [null, bd2, n2, u2];
        } else {
          return [true, cons(hd, cons(b2, bd2)), n2, u2];
        }
      }
    } else if (((al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) &&
      (!bnd.has(hd)) &&
      pairp(args) &&
      pairp(tail(args)))) {
      const [ok, p2, n1, u1] = xanThreadExpandExpr(head(tail(args)), n, used, bnd);
      if ((ok === null)) {
        return [null, p2, n1, u1];
      } else {
        const nbnd = (
          al_truthy(xanProperListP(head(args)))
            ? xanModBindSyms(xanExtractBinderNames(head(args), null), bnd)
            : bnd
        );
        const [ok2, bd2, n2, u2] = xanThreadExpandList(tail(tail(args)), n1, u1, nbnd, null);
        if ((ok2 === null)) {
          return [null, bd2, n2, u2];
        } else {
          return [true, cons(hd, cons(head(args), cons(p2, bd2))), n2, u2];
        }
      }
    } else if ((al_eq(hd, sym("lambda")) && (!bnd.has(hd)) && pairp(args))) {
      const nbnd = (
        al_truthy(xanProperListP(head(args)))
          ? xanModBindSyms(xanExtractBinderNames(head(args), null), bnd)
          : bnd
      );
      const lrest = tail(args);
      if ((pairp(lrest) &&
        al_truthy(xanArrowSymP(head(lrest))) &&
        pairp(tail(lrest)) &&
        pairp(tail(tail(lrest))))) {
        const [ok, bd2, n1, u1] = xanThreadExpandList(tail(tail(lrest)), n, used, nbnd, null);
        if ((ok === null)) {
          return [null, bd2, n1, u1];
        } else {
          return [true, cons(hd, cons(head(args), cons(head(lrest), cons(head(tail(lrest)), bd2)))), n1, u1];
        }
      } else {
        const [ok, bd2, n1, u1] = xanThreadExpandList(lrest, n, used, nbnd, null);
        if ((ok === null)) {
          return [null, bd2, n1, u1];
        } else {
          return [true, cons(hd, cons(head(args), bd2)), n1, u1];
        }
      }
    } else if (al_eq(hd, sym("cond"))) {
      const [ok, c2, n1, u1] = xanThreadExpandCond(args, n, used, bnd, null);
      if ((ok === null)) {
        return [null, c2, n1, u1];
      } else {
        return [true, cons(hd, c2), n1, u1];
      }
    } else if ((al_eq(hd, sym("case")) && pairp(args))) {
      const [ok, k2, n1, u1] = xanThreadExpandExpr(head(args), n, used, bnd);
      if ((ok === null)) {
        return [null, k2, n1, u1];
      } else {
        const [ok2, c2, n2, u2] = xanThreadExpandCase(tail(args), n1, u1, bnd, null);
        if ((ok2 === null)) {
          return [null, c2, n2, u2];
        } else {
          return [true, cons(hd, cons(k2, c2)), n2, u2];
        }
      }
    } else if ((al_eq(hd, sym("match")) && pairp(args))) {
      const [ok, s2, n1, u1] = xanThreadExpandExpr(head(args), n, used, bnd);
      if ((ok === null)) {
        return [null, s2, n1, u1];
      } else {
        const [ok2, c2, n2, u2] = xanThreadExpandMatch(tail(args), n1, u1, bnd, null);
        if ((ok2 === null)) {
          return [null, c2, n2, u2];
        } else {
          return [true, cons(hd, cons(s2, c2)), n2, u2];
        }
      }
    } else {
      const [ok, a2, n1, u1] = xanThreadExpandList(args, n, used, bnd, null);
      if ((ok === null)) {
        return [null, a2, n1, u1];
      } else {
        return [true, cons(hd, a2), n1, u1];
      }
    }
  }
}

/** Expand ->> pipelines inside inline parameter refinement predicates while binding parameter names. */
function xanThreadExpandParams(ps, n, used, bnd, acc) {
  if ((ps === null)) {
    return [true, reverse(acc), n, used, bnd];
  } else {
    const p = head(ps);
    if (al_truthy(xanRestKwP(p))) {
      return xanThreadExpandParams(tail(ps), n, used, bnd, cons(p, acc));
    } else if (symbolp(p)) {
      return xanThreadExpandParams(tail(ps), n, used, mapPut(bnd, p, true), cons(p, acc));
    } else if ((pairp(p) && al_truthy(xanProperListP(p)) && (xanProperListLen(p) === 2n) && symbolp(head(p)))) {
      return xanThreadExpandParams(tail(ps), n, used, mapPut(bnd, head(p), true), cons(p, acc));
    } else if ((pairp(p) && al_truthy(xanProperListP(p)) && (xanProperListLen(p) === 3n) && symbolp(head(p)))) {
      const nbnd = mapPut(bnd, head(p), true);
      const [ok, pr2, n1, u1] = xanThreadExpandExpr(nth(2n, p), n, used, nbnd);
      if ((ok === null)) {
        return [null, pr2, n1, u1, nbnd];
      } else {
        return xanThreadExpandParams(tail(ps), n1, u1, nbnd, cons([head(p), head(tail(p)), pr2], acc));
      }
    } else {
      return xanThreadExpandParams(tail(ps), n, used, bnd, cons(p, acc));
    }
  }
}

/** Expand ->> pipelines in return refinements, contract clauses, and function body expressions. */
function xanThreadExpandRest(rest, n, used, bnd) {
  if ((pairp(rest) &&
    al_truthy(xanArrowSymP(head(rest))) &&
    pairp(tail(rest)) &&
    pairp(tail(tail(rest))))) {
    const rt = head(tail(rest));
    const after = tail(tail(rest));
    const [ok, rt2, n1, u1] = (
  (pairp(rt) &&
    al_truthy(xanProperListP(rt)) &&
    (xanProperListLen(rt) === 2n) &&
    pairp(head(tail(rt))) &&
    (!(symbolp(head(rt)) &&
      al_truthy((() => {
        const s0 = stringDowncase(String(head(rt)));
        return (
          al_equal(s0, "?") ||
          (
            al_equal(s0, "or") ||
            (
              al_equal(s0, "tuple") ||
              (al_equal(s0, "values") || (al_equal(s0, "fn") || al_equal(s0, "struct")))
            )
          )
        );
      })()))))
    ? (() => {
      const [okp, pr2, np, up] = xanThreadExpandExpr(head(tail(rt)), n, used, mapPut(bnd, sym("result"), true));
      if ((okp === null)) {
        return [null, pr2, np, up];
      } else {
        return [true, [head(rt), pr2], np, up];
      }
    })()
    : [true, rt, n, used]
);
    if ((ok === null)) {
      return [null, rt2, n1, u1];
    } else if ((pairp(after) && al_truthy(xanCapFormP(head(after))) && pairp(tail(after)))) {
      const [ok2, b2, n2, u2] = xanThreadExpandList(tail(after), n1, u1, bnd, null);
      if ((ok2 === null)) {
        return [null, b2, n2, u2];
      } else {
        return [true, cons(head(rest), cons(rt2, cons(head(after), b2))), n2, u2];
      }
    } else {
      const [ok2, b2, n2, u2] = xanThreadExpandList(after, n1, u1, bnd, null);
      if ((ok2 === null)) {
        return [null, b2, n2, u2];
      } else {
        return [true, cons(head(rest), cons(rt2, b2)), n2, u2];
      }
    }
  } else if ((pairp(rest) && al_truthy(xanCapFormP(head(rest))) && pairp(tail(rest)))) {
    const [ok, b2, n1, u1] = xanThreadExpandList(tail(rest), n, used, bnd, null);
    if ((ok === null)) {
      return [null, b2, n1, u1];
    } else {
      return [true, cons(head(rest), b2), n1, u1];
    }
  } else {
    return xanThreadExpandList(rest, n, used, bnd, null);
  }
}

/** Expand ->> pipelines across all top-level definitions, laws, and expressions. */
function xanThreadExpandTopLoop(forms, n, used, acc) {
  if ((forms === null)) {
    return cons(true, reverse(acc));
  } else {
    const f = head(forms);
    if ((pairp(f) && al_truthy(xanProperListP(f)) && symbolp(head(f)))) {
      const hd = head(f);
      if ((al_eq(hd, sym("struct")) ||
        al_eq(hd, sym("defstruct")) ||
        al_eq(hd, sym("data")) ||
        al_eq(hd, sym("type")) ||
        al_eq(hd, sym("export")) ||
        al_eq(hd, sym("extern-c")) ||
        al_eq(hd, sym("export-c")))) {
        return xanThreadExpandTopLoop(tail(forms), n, used, cons(f, acc));
      } else if ((al_truthy(xanDefHeadP(hd)) &&
        pairp(tail(f)) &&
        pairp(tail(tail(f))) &&
        al_truthy(xanProperListP(nth(2n, f))))) {
        const [ok, ps2, n1, u1, bnd] = xanThreadExpandParams(nth(2n, f), n, used, new Map(), null);
        if ((ok === null)) {
          return cons(null, ps2);
        } else {
          const [ok2, r2, n2, u2] = xanThreadExpandRest(tail(tail(tail(f))), n1, u1, bnd);
          if ((ok2 === null)) {
            return cons(null, r2);
          } else {
            return xanThreadExpandTopLoop(tail(forms), n2, u2, cons(cons(hd, cons(head(tail(f)), cons(ps2, r2))), acc));
          }
        }
      } else if (((al_eq(hd, sym("law")) || al_eq(hd, sym("bidi-law")) || al_eq(hd, sym("verify-theorem"))) &&
        (xanProperListLen(f) >= 5n) &&
        symbolp(head(tail(f))) &&
        al_truthy(xanProperListP(nth(2n, f))))) {
        const lbnd = (al_truthy(xanAllSymbolsP(nth(2n, f))) ? xanModBindSyms(nth(2n, f), new Map()) : new Map());
        const [ok1, l2, n1, u1] = xanThreadExpandExpr(nth(3n, f), n, used, lbnd);
        if ((ok1 === null)) {
          return cons(null, l2);
        } else {
          const [ok2, r2, n2, u2] = xanThreadExpandExpr(nth(4n, f), n1, u1, lbnd);
          if ((ok2 === null)) {
            return cons(null, r2);
          } else {
            return xanThreadExpandTopLoop(tail(forms), n2, u2, cons(
              cons(hd, cons(head(tail(f)), cons(nth(2n, f), cons(l2, cons(r2, tail(tail(tail(tail(tail(f)))))))))),
              acc
            ));
          }
        }
      } else {
        const [ok, f2, n1, u1] = xanThreadExpandExpr(f, n, used, new Map());
        if ((ok === null)) {
          return cons(null, f2);
        } else {
          return xanThreadExpandTopLoop(tail(forms), n1, u1, cons(f2, acc));
        }
      }
    } else if ((pairp(f) && symbolp(head(f)) && al_eq(head(f), sym("->>")))) {
      return cons(null, "Malformed ->>: improper argument list");
    } else {
      return xanThreadExpandTopLoop(tail(forms), n, used, cons(f, acc));
    }
  }
}

/** Hygienically desugar all ->> thread-last forms across a flattened program. */
function xanExpandThreadForms(forms) {
  if ((!al_truthy(xanHasThreadLoop([forms])))) {
    return cons(true, forms);
  } else {
    const used = xanThreadUsedLoop([forms], new Map());
    return xanThreadExpandTopLoop(forms, 1n, used, null);
  }
}

/** Reject invalid uniqueness prefixes like !i64 (only vec/map/typed-vecs allowed) */
function xanValidBangTypeP(sym_2) {
  const s = stringDowncase(String(sym_2));
  if (((al_len(s) > 0n) && (al_at(s, 0n) === 33n))) {
    return ((al_len(s) > 1n) ? xanBangBaseP(al_sub(s, 1n, al_len(s))) : null);
  } else {
    return true;
  }
}

/** Return true if a resolved type expression carries a top-level '!' uniqueness sigil. */
function xanTypeIsUniqueP(ty) {
  return al_or(
    (symbolp(ty) ? xanSymBangP(ty) : null),
    () => (pairp(ty) ? (symbolp(head(ty)) ? xanSymBangP(head(ty)) : null) : null)
  );
}

/** Construct (? inner) while collapsing nested (? (? T)) into (? T). */
function xanCollapseOptType(inner) {
  if ((pairp(inner) &&
    al_truthy(xanProperListP(inner)) &&
    (xanProperListLen(inner) === 2n) &&
    symbolp(head(inner)) &&
    al_equal(stringDowncase(String(head(inner))), "?"))) {
    return inner;
  } else {
    return [sym("?"), inner];
  }
}

/** Canonicalize built-in primitive type synonym symbols (int/fixnum -> i64, string -> str, etc.) for structural deduplication. */
function xanCanonPrimSym(s) {
  const low = stringDowncase(String(s));
  if ((al_equal(low, "int") || al_equal(low, "fixnum"))) {
    return sym("i64");
  } else if (al_equal(low, "float")) {
    return sym("f64");
  } else if (al_equal(low, "boolean")) {
    return sym("bool");
  } else if (al_equal(low, "string")) {
    return sym("str");
  } else if (al_equal(low, "symbol")) {
    return sym("sym");
  } else if (al_equal(low, "vector")) {
    return sym("vec");
  } else if (al_equal(low, "function")) {
    return sym("fn");
  } else if (al_equal(low, "val")) {
    return sym("any");
  } else {
    return s;
  }
}

/** Recursively canonicalize primitive type synonyms across a list of type expressions. */
function xanCanonPrimTypeList(xs, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xanCanonPrimTypeList(tail(xs), cons(xanCanonPrimTypeExpr(head(xs)), acc));
  }
}

/** Recursively canonicalize built-in primitive type synonyms inside a type expression for union member deduplication. */
function xanCanonPrimTypeExpr(ty) {
  if (((ty === null) || al_eq(ty, true))) {
    return ty;
  } else if (symbolp(ty)) {
    return xanCanonPrimSym(ty);
  } else if ((pairp(ty) && al_truthy(xanProperListP(ty)) && symbolp(head(ty)))) {
    const hd = head(ty);
    const hs = stringDowncase(String(hd));
    const n = xanProperListLen(ty);
    if ((al_eq(hd, sym("__xan_nom")) || al_equal(hs, "struct"))) {
      return ty;
    } else if ((al_equal(hs, "fn") && ((n === 3n) || (n === 4n)) && al_truthy(xanProperListP(head(tail(ty)))))) {
      const ps = xanCanonPrimTypeList(head(tail(ty)), null);
      const rt = xanCanonPrimTypeExpr(nth(2n, ty));
      if ((n === 4n)) {
        return [sym("fn"), ps, rt, nth(3n, ty)];
      } else {
        return [sym("fn"), ps, rt];
      }
    } else {
      return cons(xanCanonPrimSym(hd), xanCanonPrimTypeList(tail(ty), null));
    }
  } else {
    return ty;
  }
}

/** Return true if a type expression equals an element already present in a list. */
function xanTypeMemberP(ty, xs) {
  if ((xs === null)) {
    return null;
  } else if (al_equal(ty, head(xs))) {
    return true;
  } else {
    return xanTypeMemberP(ty, tail(xs));
  }
}

/** Flatten nested (or ...), extract nil and (? T) nullability, reject !unique members, and deduplicate union members. */
function xanFlattenOrTypes(xs, hasNil, acc) {
  if ((xs === null)) {
    return cons(true, cons(hasNil, reverse(acc)));
  } else {
    const m = head(xs);
    if ((m === null)) {
      return xanFlattenOrTypes(tail(xs), true, acc);
    } else if (al_truthy(xanTypeIsUniqueP(m))) {
      return cons(null, ("Unique '!' type is not allowed inside (or ...) union: " + String(m)));
    } else if ((pairp(m) &&
      al_truthy(xanProperListP(m)) &&
      symbolp(head(m)) &&
      al_equal(stringDowncase(String(head(m))), "or"))) {
      return xanFlattenOrTypes(append(tail(m), tail(xs)), hasNil, acc);
    } else if ((pairp(m) &&
      al_truthy(xanProperListP(m)) &&
      (xanProperListLen(m) === 2n) &&
      symbolp(head(m)) &&
      al_equal(stringDowncase(String(head(m))), "?"))) {
      return xanFlattenOrTypes(cons(head(tail(m)), tail(xs)), true, acc);
    } else {
      const cm = xanCanonPrimTypeExpr(m);
      if (al_truthy(xanTypeMemberP(cm, acc))) {
        return xanFlattenOrTypes(tail(xs), hasNil, acc);
      } else {
        return xanFlattenOrTypes(tail(xs), hasNil, cons(cm, acc));
      }
    }
  }
}

/** Normalize a union's member type list: flatten nested (or ...), dedupe members, collapse (or T nil) -> (? T) and (or T T) -> T. */
function xanNormalizeOrType(args) {
  return xanLetOk((fr(xanFlattenOrTypes(args, null, null)))(), (() => {
    const hasNil = head(fr);
    const ms = tail(fr);
    if ((ms === null)) {
      return cons(null, "Union type (or ...) must contain at least one non-nil type");
    } else if ((tail(ms) === null)) {
      if (al_truthy(hasNil)) {
        return cons(true, xanCollapseOptType(head(ms)));
      } else {
        return cons(true, head(ms));
      }
    } else {
      const u = cons(sym("or"), ms);
      if (al_truthy(hasNil)) {
        return cons(true, xanCollapseOptType(u));
      } else {
        return cons(true, u);
      }
    }
  })());
}

/** Validate (or ...) syntactic arguments: each is either nil or a non-unique type expression, with at least one non-nil member. */
function xanOrTypeArgsP(xs, tmap, tparams, epSet, allowNom, seenNonnull) {
  if ((xs === null)) {
    return seenNonnull;
  } else if (pairp(xs)) {
    const a = head(xs);
    if ((a === null)) {
      return xanOrTypeArgsP(tail(xs), tmap, tparams, epSet, allowNom, seenNonnull);
    } else if (al_truthy(xanTypeExprPIn(a, tmap, tparams, epSet, true, allowNom, null))) {
      return xanOrTypeArgsP(tail(xs), tmap, tparams, epSet, allowNom, true);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Return true if any element in a list of type expressions mentions future or (future T) directly or via struct/data fields. */
function xanTypeListMentionsFutureP(xs, smap, dmap, visited) {
  if ((xs === null)) {
    return null;
  } else if (al_truthy(xanTypeMentionsFutureP(head(xs), smap, dmap, visited))) {
    return true;
  } else {
    return xanTypeListMentionsFutureP(tail(xs), smap, dmap, visited);
  }
}

/** Return true if any (field-name . field-type) spec mentions future or (future T) directly or transitively. */
function xanFieldsMentionFutureP(fspecs, smap, dmap, visited) {
  if ((fspecs === null)) {
    return null;
  } else if (al_truthy(xanTypeMentionsFutureP(tail(head(fspecs)), smap, dmap, visited))) {
    return true;
  } else {
    return xanFieldsMentionFutureP(tail(fspecs), smap, dmap, visited);
  }
}

/** Return true if any ADT variant field spec mentions future or (future T) directly or transitively. */
function xanVariantsMentionFutureP(vs, smap, dmap, visited) {
  if ((vs === null)) {
    return null;
  } else if (al_truthy(xanFieldsMentionFutureP(tail(head(vs)), smap, dmap, visited))) {
    return true;
  } else {
    return xanVariantsMentionFutureP(tail(vs), smap, dmap, visited);
  }
}

/** Return true if a resolved type expression mentions future or (future T) directly or through referenced struct/data fields. */
function xanTypeMentionsFutureP(ty, smap, dmap, visited) {
  if (symbolp(ty)) {
    if (al_equal(stringDowncase(String(ty)), "future")) {
      return true;
    } else if (((!(smap === null)) && smap.has(ty) && (!visited.has(ty)))) {
      return xanFieldsMentionFutureP(al_at(smap.get(ty), 1n), smap, dmap, mapPut(visited, ty, true));
    } else if (((!(dmap === null)) && dmap.has(ty) && (!visited.has(ty)))) {
      return xanVariantsMentionFutureP(al_at(dmap.get(ty), 1n), smap, dmap, mapPut(visited, ty, true));
    } else {
      return null;
    }
  } else if ((pairp(ty) && al_truthy(xanProperListP(ty)) && symbolp(head(ty)))) {
    const hd = head(ty);
    const s = stringDowncase(String(hd));
    if (al_equal(s, "future")) {
      return true;
    } else if (((al_eq(hd, sym("__xan_nom")) || al_equal(s, "struct")) &&
      (xanProperListLen(ty) === 2n) &&
      symbolp(head(tail(ty))))) {
      return xanTypeMentionsFutureP(head(tail(ty)), smap, dmap, visited);
    } else if ((al_equal(s, "fn") &&
      ((xanProperListLen(ty) === 3n) || (xanProperListLen(ty) === 4n)) &&
      al_truthy(xanProperListP(head(tail(ty)))))) {
      return al_or(
        xanTypeListMentionsFutureP(head(tail(ty)), smap, dmap, visited),
        () => xanTypeMentionsFutureP(nth(2n, ty), smap, dmap, visited)
      );
    } else if (((!(smap === null)) && smap.has(hd))) {
      return al_or(
        xanTypeListMentionsFutureP(tail(ty), smap, dmap, visited),
        () => (
          (!visited.has(hd))
            ? xanFieldsMentionFutureP(al_at(smap.get(hd), 1n), smap, dmap, mapPut(visited, hd, true))
            : null
        )
      );
    } else if (((!(dmap === null)) && dmap.has(hd))) {
      return al_or(
        xanTypeListMentionsFutureP(tail(ty), smap, dmap, visited),
        () => (
          (!visited.has(hd))
            ? xanVariantsMentionFutureP(al_at(dmap.get(hd), 1n), smap, dmap, mapPut(visited, hd, true))
            : null
        )
      );
    } else {
      return xanTypeListMentionsFutureP(tail(ty), smap, dmap, visited);
    }
  } else {
    return null;
  }
}

/** Validate that every type argument in a parameterized type list is a well-formed type expression. */
function xanTypeExprListP(xs, tmap, tparams, epSet, intarg, allowNom, allowVal) {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    return (
      al_truthy(xanTypeExprPIn(head(xs), tmap, tparams, epSet, intarg, allowNom, allowVal))
        ? xanTypeExprListP(tail(xs), tmap, tparams, epSet, intarg, allowNom, allowVal)
        : null
    );
  } else {
    return null;
  }
}

/** Check syntactic well-formedness and arity of a type expression, enforcing top-level-only '!', effect scope, and return-only (values ...). */
function xanTypeExprPIn(expr, tmap, tparams, epSet, intarg, allowNom, allowVal) {
  if (symbolp(expr)) {
    if (((expr === null) || al_eq(expr, true))) {
      return null;
    } else if (al_truthy(xanSymBangP(expr))) {
      return ((intarg === null) ? xanValidBangTypeP(expr) : null);
    } else {
      return (
        ((!(tparams === null)) && tparams.has(expr))
          ? true
          : al_or(
            xanKnownPrimTypeP(expr),
            () => (
              al_bool((!(tmap === null))) &&
              (al_bool(tmap.has(expr)) && al_bool((xanTmapArity(tmap, expr) === 0n)))
            )
          )
      );
    }
  } else if ((pairp(expr) &&
    al_truthy(xanProperListP(expr)) &&
    symbolp(head(expr)) &&
    (!(head(expr) === null)) &&
    (!(al_eq(head(expr), true))))) {
    const hd = head(expr);
    const args = tail(expr);
    const s = stringDowncase(String(hd));
    const bs = xanUnbangTypeStr(hd);
    const n = xanProperListLen(args);
    if ((al_truthy(allowNom) && al_eq(hd, sym("__xan_nom")))) {
      return (
        al_bool((n === 1n)) &&
        (
          symbolp(head(args)) &&
          (
            al_bool((!(head(args) === null))) &&
            (
              al_bool((!(al_eq(head(args), true)))) &&
              (
                al_bool((!(tmap === null))) &&
                (al_bool(tmap.has(head(args))) && al_bool((xanTmapArity(tmap, head(args)) === 0n)))
              )
            )
          )
        )
      );
    } else if (al_truthy(xanSymBangP(hd))) {
      if ((!(intarg === null))) {
        return null;
      } else if (al_equal(s, "!vec")) {
        return (
          al_truthy(((n === 1n) ? true : ((n === 2n) ? xanTylenLitP(head(tail(args))) : null)))
            ? xanTypeExprPIn(head(args), tmap, tparams, epSet, true, allowNom, null)
            : null
        );
      } else if (al_equal(s, "!map")) {
        return ((n === 2n) ? xanTypeExprListP(args, tmap, tparams, epSet, true, allowNom, null) : null);
      } else if (al_truthy(xanPackedVecBaseP(bs))) {
        return ((n === 1n) ? xanTylenLitP(head(args)) : null);
      } else {
        return null;
      }
    } else if (al_truthy(xanPackedVecBaseP(s))) {
      return ((n === 1n) ? xanTylenLitP(head(args)) : null);
    } else if (al_equal(s, "vec")) {
      return (
        al_truthy(((n === 1n) ? true : ((n === 2n) ? xanTylenLitP(head(tail(args))) : null)))
          ? xanTypeExprPIn(head(args), tmap, tparams, epSet, true, allowNom, null)
          : null
      );
    } else if ((al_equal(s, "list") ||
      al_equal(s, "pvec") ||
      al_equal(s, "?") ||
      al_equal(s, "future") ||
      al_equal(s, "pid"))) {
      return ((n === 1n) ? xanTypeExprPIn(head(args), tmap, tparams, epSet, true, allowNom, null) : null);
    } else if (al_equal(s, "or")) {
      return ((n >= 2n) ? xanOrTypeArgsP(args, tmap, tparams, epSet, allowNom, null) : null);
    } else if ((al_equal(s, "map") || al_equal(s, "pair"))) {
      return ((n === 2n) ? xanTypeExprListP(args, tmap, tparams, epSet, true, allowNom, null) : null);
    } else if (al_equal(s, "tuple")) {
      return ((n >= 1n) ? xanTypeExprListP(args, tmap, tparams, epSet, true, allowNom, null) : null);
    } else if (al_equal(s, "values")) {
      return (
        al_truthy(allowVal)
          ? ((n >= 1n) ? xanTypeExprListP(args, tmap, tparams, epSet, true, allowNom, null) : null)
          : null
      );
    } else if (al_equal(s, "struct")) {
      return (
        al_bool((n === 1n)) &&
        (
          symbolp(head(args)) &&
          (
            al_bool((!(head(args) === null))) &&
            (
              al_bool((!(al_eq(head(args), true)))) &&
              (
                al_bool((!al_truthy(xanSymBangP(head(args))))) &&
                (
                  al_bool((!(tmap === null))) &&
                  (al_bool(tmap.has(head(args))) && al_bool((xanTmapArity(tmap, head(args)) === 0n)))
                )
              )
            )
          )
        )
      );
    } else if (al_equal(s, "fn")) {
      return (
        ((n === 2n) || (n === 3n))
          ? (
            al_truthy(xanProperListP(head(args)))
              ? (
                al_truthy(xanTypeExprListP(head(args), tmap, tparams, epSet, true, allowNom, null))
                  ? (
                    al_truthy(xanTypeExprPIn(head(tail(args)), tmap, tparams, epSet, true, allowNom, true))
                      ? ((n === 2n) ? true : xanValidFnEffP(nth(2n, args), epSet))
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      );
    } else if (((!(tmap === null)) && tmap.has(hd) && (xanTmapArity(tmap, hd) > 0n))) {
      return (
        (n === xanTmapArity(tmap, hd))
          ? xanTypeArgsP(args, xanTmapEpflags(tmap, hd), tmap, tparams, epSet, allowNom)
          : null
      );
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Validate the arguments of a declared parameterized type, checking effect binder positions as effects
 * (an in-scope !e, a concrete capability, a capability list, or nil for pure) and all others as types.
 */
function xanTypeArgsP(args, flags, tmap, tparams, epSet, allowNom) {
  if ((args === null)) {
    return true;
  } else if ((!pairp(args))) {
    return null;
  } else if ((pairp(flags) && al_truthy(head(flags)))) {
    return (
      al_truthy(xanValidFnEffP(head(args), epSet))
        ? xanTypeArgsP(tail(args), tail(flags), tmap, tparams, epSet, allowNom)
        : null
    );
  } else {
    return (
      al_truthy(xanTypeExprPIn(head(args), tmap, tparams, epSet, true, allowNom, null))
        ? xanTypeArgsP(tail(args), (pairp(flags) ? tail(flags) : null), tmap, tparams, epSet, allowNom)
        : null
    );
  }
}

/** Check whether a raw top-level syntactic type expression is well-formed (forbidding internal __xan_nom wrappers). */
function xanTypeExprP(expr, tmap, tparams, epSet, allowVal) {
  return xanTypeExprPIn(expr, tmap, tparams, epSet, null, null, allowVal);
}

/** Check whether an alias-expanded type expression is well-formed, permitting internal __xan_nom nominal wrappers. */
function xanTypeExprExpandedP(expr, tmap, tparams, epSet, allowVal) {
  return xanTypeExprPIn(expr, tmap, tparams, epSet, null, true, allowVal);
}

/**
 * Canonicalize type expression into internal kind representation:
 * 'int | 'float | 'bool | 'null | 'str | 'sym | 'slice | 'pid | (cons 'pid msg-k) | 'i64vec | 'i32vec | 'u8vec | 'f32vec | 'f64vec
 * | 'vec | (cons 'vec ek) | 'pvec | (cons 'pvec ek) | 'map | (cons 'map (cons kk vk))
 * | 'pair | (cons 'pair (cons ak bk)) | 'fn | (cons 'fn (cons aks rk))
 * | (cons 'fn-eff (cons eff-list (cons aks rk))) | (cons 'opt inner) | (cons 'union member-ks)
 * | (cons 'tuple elem-ks) | (cons 'values slot-ks)
 * | 'list | (cons 'list elem-k) | (cons 'struct (cons sname args))
 * | (cons 'data (cons dname args)) | (cons 'tparam sym) | 'any
 * Canonicalize a list of type argument expressions into internal semantic kinds with intarg context.
 */
function xanTypeKindListIn(xs, smap, dmap, tpBind, intarg, acc) {
  if ((xs === null)) {
    return cons(true, reverse(acc));
  } else {
    const k = xanTypeKindIn(head(xs), smap, dmap, tpBind, intarg);
    if ((k === null)) {
      return cons(null, null);
    } else {
      return xanTypeKindListIn(tail(xs), smap, dmap, tpBind, intarg, cons(k, acc));
    }
  }
}

/** Flatten and deduplicate union member kinds, pulling nullability into has-nil so (? T) and (or T nil) share one canonical form. */
function xanFlattenUnionKinds(ks, hasNil, acc) {
  if ((ks === null)) {
    return cons(hasNil, reverse(acc));
  } else {
    const k = head(ks);
    if (al_eq(k, sym("null"))) {
      return xanFlattenUnionKinds(tail(ks), true, acc);
    } else if ((pairp(k) && al_eq(head(k), sym("opt")))) {
      return xanFlattenUnionKinds(cons(tail(k), tail(ks)), true, acc);
    } else if ((pairp(k) && al_eq(head(k), sym("union")))) {
      return xanFlattenUnionKinds(append(tail(k), tail(ks)), hasNil, acc);
    } else if (al_truthy(xanTypeMemberP(k, acc))) {
      return xanFlattenUnionKinds(tail(ks), hasNil, acc);
    } else {
      return xanFlattenUnionKinds(tail(ks), hasNil, cons(k, acc));
    }
  }
}

/** Build a canonical union, optional, or collapsed singleton semantic kind from a non-empty list of member kinds. */
function xanMakeUnionKind(ks) {
  const fr = xanFlattenUnionKinds(ks, null, null);
  const hasNil = head(fr);
  const ms = tail(fr);
  if ((ms === null)) {
    if (al_truthy(hasNil)) {
      return sym("null");
    } else {
      return null;
    }
  } else if ((tail(ms) === null)) {
    if (al_truthy(hasNil)) {
      return cons(sym("opt"), head(ms));
    } else {
      return head(ms);
    }
  } else {
    const u = cons(sym("union"), ms);
    if (al_truthy(hasNil)) {
      return cons(sym("opt"), u);
    } else {
      return u;
    }
  }
}

/** Canonicalize raw (or ...) member expressions (permitting nil members) into internal kinds for union formation. */
function xanOrMemberKindsIn(xs, smap, dmap, tpBind, acc) {
  if ((xs === null)) {
    return cons(true, reverse(acc));
  } else {
    const x = head(xs);
    if ((x === null)) {
      return xanOrMemberKindsIn(tail(xs), smap, dmap, tpBind, cons(sym("null"), acc));
    } else {
      const k = xanTypeKindIn(x, smap, dmap, tpBind, true);
      if ((k === null)) {
        return cons(null, null);
      } else {
        return xanOrMemberKindsIn(tail(xs), smap, dmap, tpBind, cons(k, acc));
      }
    }
  }
}

/** Canonicalize a validated type expression into internal kind representation while enforcing top-level-only '!'. */
function xanTypeKindIn(expr, smap, dmap, tpBind, intarg) {
  if ((expr === null)) {
    return null;
  } else if (symbolp(expr)) {
    if (((!(tpBind === null)) && tpBind.has(expr))) {
      return tpBind.get(expr);
    } else if (al_truthy(xanSymBangP(expr))) {
      if ((al_truthy(intarg) || (!al_truthy(xanValidBangTypeP(expr))))) {
        return null;
      } else {
        const s = xanUnbangTypeStr(expr);
        if (al_equal(s, "i64-vec")) {
          return sym("i64vec");
        } else if (al_equal(s, "i32-vec")) {
          return sym("i32vec");
        } else if (al_equal(s, "u8-vec")) {
          return sym("u8vec");
        } else if (al_equal(s, "f32-vec")) {
          return sym("f32vec");
        } else if (al_equal(s, "f64-vec")) {
          return sym("f64vec");
        } else if (al_equal(s, "vec")) {
          return sym("vec");
        } else if (al_equal(s, "map")) {
          return sym("map");
        } else {
          return null;
        }
      }
    } else {
      const s = stringDowncase(String(expr));
      if ((al_equal(s, "i64") || al_equal(s, "int") || al_equal(s, "fixnum"))) {
        return sym("int");
      } else if ((al_equal(s, "f64") || al_equal(s, "float"))) {
        return sym("float");
      } else if ((al_equal(s, "bool") || al_equal(s, "boolean"))) {
        return sym("bool");
      } else if ((al_equal(s, "str") || al_equal(s, "string"))) {
        return sym("str");
      } else if ((al_equal(s, "sym") || al_equal(s, "symbol"))) {
        return sym("sym");
      } else if (al_equal(s, "slice")) {
        return sym("slice");
      } else if (al_equal(s, "pid")) {
        return sym("pid");
      } else if (al_equal(s, "i64-vec")) {
        return sym("i64vec");
      } else if (al_equal(s, "i32-vec")) {
        return sym("i32vec");
      } else if (al_equal(s, "u8-vec")) {
        return sym("u8vec");
      } else if (al_equal(s, "f32-vec")) {
        return sym("f32vec");
      } else if (al_equal(s, "f64-vec")) {
        return sym("f64vec");
      } else if ((al_equal(s, "vec") || al_equal(s, "vector"))) {
        return sym("vec");
      } else if (al_equal(s, "pvec")) {
        return sym("pvec");
      } else if (al_equal(s, "map")) {
        return sym("map");
      } else if (al_equal(s, "list")) {
        return sym("list");
      } else if (al_equal(s, "pair")) {
        return sym("pair");
      } else if ((al_equal(s, "fn") || al_equal(s, "function"))) {
        return sym("fn");
      } else if ((al_equal(s, "any") || al_equal(s, "val"))) {
        return sym("any");
      } else if (al_equal(s, "future")) {
        return null;
      } else if (((!(smap === null)) && smap.has(expr) && (xanProperListLen(al_at(smap.get(expr), 0n)) === 0n))) {
        return cons(sym("struct"), cons(expr, null));
      } else if (((!(dmap === null)) && dmap.has(expr) && (xanProperListLen(al_at(dmap.get(expr), 0n)) === 0n))) {
        return cons(sym("data"), cons(expr, null));
      } else {
        return null;
      }
    }
  } else if ((pairp(expr) && al_truthy(xanProperListP(expr)) && symbolp(head(expr)))) {
    const hd = head(expr);
    const args = tail(expr);
    const s = stringDowncase(String(hd));
    const n = xanProperListLen(args);
    if ((al_eq(hd, sym("__xan_nom")) && (n === 1n) && symbolp(head(args)))) {
      const nm = head(args);
      if (((!(smap === null)) && smap.has(nm) && (xanProperListLen(al_at(smap.get(nm), 0n)) === 0n))) {
        return cons(sym("struct"), cons(nm, null));
      } else if (((!(dmap === null)) && dmap.has(nm) && (xanProperListLen(al_at(dmap.get(nm), 0n)) === 0n))) {
        return cons(sym("data"), cons(nm, null));
      } else {
        return null;
      }
    } else if (al_truthy(xanSymBangP(hd))) {
      if ((!(intarg === null))) {
        return null;
      } else if ((al_equal(s, "!vec") &&
        ((n === 1n) || ((n === 2n) && al_truthy(xanTylenLitP(head(tail(args)))))))) {
        const ek = xanTypeKindIn(head(args), smap, dmap, tpBind, true);
        if ((ek === null)) {
          return null;
        } else {
          return cons(sym("vec"), ek);
        }
      } else if ((al_equal(s, "!map") && (n === 2n))) {
        const kk = xanTypeKindIn(nth(0n, args), smap, dmap, tpBind, true);
        const vk = xanTypeKindIn(nth(1n, args), smap, dmap, tpBind, true);
        if (((kk === null) || (vk === null))) {
          return null;
        } else {
          return cons(sym("map"), cons(kk, vk));
        }
      } else if ((al_truthy(xanPackedVecBaseP(xanUnbangTypeStr(hd))) &&
        (n === 1n) &&
        al_truthy(xanTylenLitP(head(args))))) {
        return xanPackedVecKind(xanUnbangTypeStr(hd));
      } else {
        return null;
      }
    } else if ((al_truthy(xanPackedVecBaseP(s)) && (n === 1n) && al_truthy(xanTylenLitP(head(args))))) {
      return xanPackedVecKind(s);
    } else if ((al_equal(s, "?") && (n === 1n))) {
      const ik = xanTypeKindIn(head(args), smap, dmap, tpBind, true);
      if ((ik === null)) {
        return null;
      } else if ((pairp(ik) && al_eq(head(ik), sym("opt")))) {
        return ik;
      } else {
        return cons(sym("opt"), ik);
      }
    } else if ((al_equal(s, "or") && (n >= 2n))) {
      const kr = xanOrMemberKindsIn(args, smap, dmap, tpBind, null);
      if ((head(kr) === null)) {
        return null;
      } else {
        const uk = xanMakeUnionKind(tail(kr));
        if (al_eq(uk, sym("null"))) {
          return null;
        } else {
          return uk;
        }
      }
    } else if ((al_equal(s, "pid") && (n === 1n))) {
      const mk = xanTypeKindIn(head(args), smap, dmap, tpBind, true);
      if ((mk === null)) {
        return null;
      } else {
        return cons(sym("pid"), mk);
      }
    } else if ((al_equal(s, "tuple") && (n >= 1n))) {
      const kr = xanTypeKindListIn(args, smap, dmap, tpBind, true, null);
      if ((head(kr) === null)) {
        return null;
      } else {
        return cons(sym("tuple"), tail(kr));
      }
    } else if ((al_equal(s, "values") && (n >= 1n))) {
      const kr = xanTypeKindListIn(args, smap, dmap, tpBind, true, null);
      if ((head(kr) === null)) {
        return null;
      } else {
        return cons(sym("values"), tail(kr));
      }
    } else if (al_equal(s, "future")) {
      return null;
    } else if ((al_equal(s, "list") && (n === 1n))) {
      const ek = xanTypeKindIn(head(args), smap, dmap, tpBind, true);
      if ((ek === null)) {
        return null;
      } else {
        return cons(sym("list"), ek);
      }
    } else if ((al_equal(s, "vec") &&
      ((n === 1n) || ((n === 2n) && al_truthy(xanTylenLitP(head(tail(args)))))))) {
      const ek = xanTypeKindIn(head(args), smap, dmap, tpBind, true);
      if ((ek === null)) {
        return null;
      } else {
        return cons(sym("vec"), ek);
      }
    } else if ((al_equal(s, "pvec") && (n === 1n))) {
      const ek = xanTypeKindIn(head(args), smap, dmap, tpBind, true);
      if ((ek === null)) {
        return null;
      } else {
        return cons(sym("pvec"), ek);
      }
    } else if ((al_equal(s, "map") && (n === 2n))) {
      const kk = xanTypeKindIn(nth(0n, args), smap, dmap, tpBind, true);
      const vk = xanTypeKindIn(nth(1n, args), smap, dmap, tpBind, true);
      if (((kk === null) || (vk === null))) {
        return null;
      } else {
        return cons(sym("map"), cons(kk, vk));
      }
    } else if ((al_equal(s, "pair") && (n === 2n))) {
      const ak = xanTypeKindIn(nth(0n, args), smap, dmap, tpBind, true);
      const bk = xanTypeKindIn(nth(1n, args), smap, dmap, tpBind, true);
      if (((ak === null) || (bk === null))) {
        return null;
      } else {
        return cons(sym("pair"), cons(ak, bk));
      }
    } else if ((al_equal(s, "fn") && ((n === 2n) || (n === 3n)) && al_truthy(xanProperListP(head(args))))) {
      const akr = xanTypeKindListIn(head(args), smap, dmap, tpBind, true, null);
      const rk = xanTypeKindIn(head(tail(args)), smap, dmap, tpBind, true);
      const er = ((n === 3n) ? xanNormFnEffBound(nth(2n, args), tpBind) : cons(true, null));
      if (((head(akr) === null) || (rk === null) || (head(er) === null))) {
        return null;
      } else {
        const enorm = tail(er);
        if ((enorm === null)) {
          return cons(sym("fn"), cons(tail(akr), rk));
        } else {
          return cons(sym("fn-eff"), cons(enorm, cons(tail(akr), rk)));
        }
      }
    } else if ((al_equal(s, "struct") &&
      (n === 1n) &&
      symbolp(head(args)) &&
      (!(smap === null)) &&
      smap.has(head(args)) &&
      (xanProperListLen(al_at(smap.get(head(args)), 0n)) === 0n))) {
      return cons(sym("struct"), cons(head(args), null));
    } else if (((!(smap === null)) &&
      smap.has(hd) &&
      (n > 0n) &&
      (n === xanProperListLen(al_at(smap.get(hd), 0n))))) {
      const kr = xanTypeKindArgsIn(args, xanTparamEpflags(al_at(smap.get(hd), 0n)), smap, dmap, tpBind, null);
      if ((head(kr) === null)) {
        return null;
      } else {
        return cons(sym("struct"), cons(hd, tail(kr)));
      }
    } else if (((!(dmap === null)) &&
      dmap.has(hd) &&
      (n > 0n) &&
      (n === xanProperListLen(al_at(dmap.get(hd), 0n))))) {
      const kr = xanTypeKindArgsIn(args, xanTparamEpflags(al_at(dmap.get(hd), 0n)), smap, dmap, tpBind, null);
      if ((head(kr) === null)) {
        return null;
      } else {
        return cons(sym("data"), cons(hd, tail(kr)));
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Canonicalize a declared type's arguments, turning effect binder positions into opaque (eff . names) kinds so an
 * impure instantiation never collapses onto the pure one, and leaving value positions as ordinary kinds.
 */
function xanTypeKindArgsIn(args, flags, smap, dmap, tpBind, acc) {
  if ((args === null)) {
    return cons(true, reverse(acc));
  } else if ((pairp(flags) && al_truthy(head(flags)))) {
    const er = xanNormFnEffBound(head(args), tpBind);
    if ((head(er) === null)) {
      return cons(null, null);
    } else {
      return xanTypeKindArgsIn(tail(args), tail(flags), smap, dmap, tpBind, cons(cons(sym("eff"), tail(er)), acc));
    }
  } else {
    const k = xanTypeKindIn(head(args), smap, dmap, tpBind, true);
    if ((k === null)) {
      return cons(null, null);
    } else {
      return xanTypeKindArgsIn(tail(args), (pairp(flags) ? tail(flags) : null), smap, dmap, tpBind, cons(k, acc));
    }
  }
}

/** Map a packed vector base name to its internal semantic kind. */
function xanPackedVecKind(s) {
  if (al_equal(s, "i64-vec")) {
    return sym("i64vec");
  } else if (al_equal(s, "i32-vec")) {
    return sym("i32vec");
  } else if (al_equal(s, "u8-vec")) {
    return sym("u8vec");
  } else if (al_equal(s, "f32-vec")) {
    return sym("f32vec");
  } else if (al_equal(s, "f64-vec")) {
    return sym("f64vec");
  } else {
    return null;
  }
}

/**
 * Normalize one effect token under the active type-parameter bindings: a bound effect parameter contributes the
 * effects it was instantiated with, an unbound one keeps its own name, and a non-effect binding fails closed.
 */
function xanNormFnEffTok(c, tpBind, acc) {
  if (((!(tpBind === null)) && tpBind.has(c))) {
    const k = tpBind.get(c);
    if ((pairp(k) && al_eq(head(k), sym("eff")))) {
      return cons(true, xanNormFnEffList(tail(k), acc));
    } else {
      return cons(null, null);
    }
  } else {
    return cons(true, xanInsertStrSorted(stringDowncase(String(c)), acc));
  }
}

/** Fold a validated effect-token list into a canonical effect-name list, resolving bound effect parameters. */
function xanNormFnEffBoundList(xs, tpBind, acc) {
  if ((xs === null)) {
    return cons(true, acc);
  } else {
    const r = xanNormFnEffTok(head(xs), tpBind, acc);
    if ((head(r) === null)) {
      return cons(null, null);
    } else {
      return xanNormFnEffBoundList(tail(xs), tpBind, tail(r));
    }
  }
}

/**
 * Canonicalize a (fn ...) effect annotation while substituting instantiated effect parameters, returning
 * (ok . effect-names) so an effect parameter bound to a non-effect kind leaves the whole type unmodelled.
 */
function xanNormFnEffBound(eff, tpBind) {
  if ((eff === null)) {
    return cons(true, null);
  } else if (symbolp(eff)) {
    if (al_equal(stringDowncase(String(eff)), "!pure")) {
      return cons(true, null);
    } else {
      return xanNormFnEffTok(eff, tpBind, null);
    }
  } else if (pairp(eff)) {
    return xanNormFnEffBoundList(eff, tpBind, null);
  } else {
    return cons(true, null);
  }
}

/** Canonicalize a validated top-level syntactic type expression into the verifier's internal kind representation. */
function xanTypeKind(expr, smap, dmap, tpBind) {
  return xanTypeKindIn(expr, smap, dmap, tpBind, null);
}

/** Return true if a semantic kind represents any tagged vector type ('vec or (vec . elem)), excluding pvec. */
function xanVecKindP(k) {
  return (al_eq(k, sym("vec")) || (pairp(k) && al_eq(head(k), sym("vec"))));
}

/** Return true if a semantic kind represents any list type ('list, 'empty-list, or (list . elem)). */
function xanListKindP(k) {
  return (
    al_eq(k, sym("list")) ||
    (al_eq(k, sym("empty-list")) || (pairp(k) && al_eq(head(k), sym("list"))))
  );
}

/** Return true if a semantic kind represents a nullable (? T) type. */
function xanOptKindP(k) {
  return (pairp(k) && al_eq(head(k), sym("opt")));
}

/** Return true if a semantic kind represents a bare or parameterized pid type ('pid or (pid . M)). */
function xanPidKindP(k) {
  return (al_eq(k, sym("pid")) || (pairp(k) && al_eq(head(k), sym("pid"))));
}

/** Return true if a semantic kind represents a normalized union (union k1 k2 ...) type. */
function xanUnionKindP(k) {
  return (pairp(k) && al_eq(head(k), sym("union")));
}

/** Return true if any member kind in a list is 'bool or recursively contains a top-level 'bool alternative. */
function xanKindListHasBoolP(ks) {
  if ((ks === null)) {
    return null;
  } else if (al_truthy(xanBoolOrOptBoolP(head(ks)))) {
    return true;
  } else {
    return xanKindListHasBoolP(tail(ks));
  }
}

/** Return true if any member kind in a list is 'int or contains 'int as a union/nullable alternative. */
function xanKindListHasIntP(ks) {
  if ((ks === null)) {
    return null;
  } else if ((al_eq(head(ks), sym("int")) || al_truthy(xanKindOptOrUnionHasIntP(head(ks))))) {
    return true;
  } else {
    return xanKindListHasIntP(tail(ks));
  }
}

/** Return true if a nullable (? ...) or union (union ...) kind admits 'int values requiring fix61 bounds at boundaries. */
function xanKindOptOrUnionHasIntP(k) {
  if (al_truthy(xanOptKindP(k))) {
    return (al_eq(tail(k), sym("int")) ? true : xanKindOptOrUnionHasIntP(tail(k)));
  } else if (al_truthy(xanUnionKindP(k))) {
    return xanKindListHasIntP(tail(k));
  } else {
    return null;
  }
}

/** Return true if a semantic kind represents a fixed-arity (tuple T1 ... TN) type. */
function xanTupleKindP(k) {
  return (pairp(k) && al_eq(head(k), sym("tuple")));
}

/** Return true if a semantic kind represents a multi-value (values T1 ... TN) return type. */
function xanValuesKindP(k) {
  return (pairp(k) && al_eq(head(k), sym("values")));
}

/** Return true if any semantic kind in a list is 'any or nests 'any inside a compound type. */
function xanKindHasAnyListP(ks) {
  if ((ks === null)) {
    return null;
  } else if (al_truthy(xanKindHasAnyP(head(ks)))) {
    return true;
  } else {
    return xanKindHasAnyListP(tail(ks));
  }
}

/** Return true if a semantic kind is 'any or nests 'any inside a container, pair, fn, opt, union, pid, tuple, values, struct, or data kind. */
function xanKindHasAnyP(k) {
  if (al_eq(k, sym("any"))) {
    return true;
  } else if ((!pairp(k))) {
    return null;
  } else {
    const tag = head(k);
    if ((al_eq(tag, sym("list")) ||
      al_eq(tag, sym("vec")) ||
      al_eq(tag, sym("pvec")) ||
      al_eq(tag, sym("opt")) ||
      al_eq(tag, sym("pid")))) {
      return xanKindHasAnyP(tail(k));
    } else if ((al_eq(tag, sym("tuple")) || al_eq(tag, sym("values")) || al_eq(tag, sym("union")))) {
      return xanKindHasAnyListP(tail(k));
    } else if ((al_eq(tag, sym("map")) || al_eq(tag, sym("pair")))) {
      return al_or(xanKindHasAnyP(head(tail(k))), () => xanKindHasAnyP(tail(tail(k))));
    } else if (al_eq(tag, sym("fn"))) {
      return al_or(xanKindHasAnyListP(head(tail(k))), () => xanKindHasAnyP(tail(tail(k))));
    } else if (al_eq(tag, sym("fn-eff"))) {
      return al_or(xanKindHasAnyListP(head(tail(tail(k)))), () => xanKindHasAnyP(tail(tail(tail(k)))));
    } else if ((al_eq(tag, sym("struct")) || al_eq(tag, sym("data")))) {
      return xanKindHasAnyListP(tail(tail(k)));
    } else {
      return null;
    }
  }
}

/** Pointwise strict semantic kind compatibility over two equal-length lists of kinds. */
function xanKindListCompatP(as, es) {
  if (((as === null) && (es === null))) {
    return true;
  } else if (((as === null) || (es === null))) {
    return null;
  } else if (al_truthy(xanKindCompatP(head(as), head(es)))) {
    return xanKindListCompatP(tail(as), tail(es));
  } else {
    return null;
  }
}

/** Return true if every member kind in actual-members is compatible with expected. */
function xanKindAllCompatP(actualMembers, expected) {
  if ((actualMembers === null)) {
    return true;
  } else if (al_truthy(xanKindCompatP(head(actualMembers), expected))) {
    return xanKindAllCompatP(tail(actualMembers), expected);
  } else {
    return null;
  }
}

/** Return true if actual is compatible with at least one member kind in expected-members. */
function xanKindAnyCompatP(actual, expectedMembers) {
  if ((expectedMembers === null)) {
    return null;
  } else if (al_truthy(xanKindCompatP(actual, head(expectedMembers)))) {
    return true;
  } else {
    return xanKindAnyCompatP(actual, tail(expectedMembers));
  }
}

/** Check strict semantic kind compatibility (rejecting any/nested-any, supporting null, (? T), (or ...), (pid M), (tuple ...), (values ...), and pure->eff fn). */
function xanKindCompatP(actual, expected) {
  if ((al_truthy(xanKindHasAnyP(expected)) || al_truthy(xanKindHasAnyP(actual)))) {
    return null;
  } else if (al_equal(actual, expected)) {
    return true;
  } else if (al_truthy(xanUnionKindP(actual))) {
    return xanKindAllCompatP(tail(actual), expected);
  } else if ((al_truthy(xanOptKindP(actual)) && al_truthy(xanUnionKindP(expected)))) {
    return (
      al_truthy(xanKindCompatP(tail(actual), expected))
        ? xanKindCompatP(sym("null"), expected)
        : null
    );
  } else if (al_truthy(xanUnionKindP(expected))) {
    return xanKindAnyCompatP(actual, tail(expected));
  } else if ((pairp(actual) &&
    al_eq(head(actual), sym("pid")) &&
    pairp(expected) &&
    al_eq(head(expected), sym("pid")))) {
    return (
      al_truthy(xanKindCompatP(tail(actual), tail(expected)))
        ? xanKindCompatP(tail(expected), tail(actual))
        : null
    );
  } else if ((al_eq(actual, sym("empty-list")) && al_truthy(xanListKindP(expected)))) {
    return true;
  } else if ((al_eq(actual, sym("null")) &&
    (al_eq(expected, sym("bool")) ||
      al_truthy(xanListKindP(expected)) ||
      al_truthy(xanOptKindP(expected))))) {
    return true;
  } else if ((al_truthy(xanOptKindP(expected)) && al_truthy(xanOptKindP(actual)))) {
    return xanKindCompatP(tail(actual), tail(expected));
  } else if ((al_truthy(xanOptKindP(expected)) && (!al_truthy(xanOptKindP(actual))))) {
    return xanKindCompatP(actual, tail(expected));
  } else if ((al_truthy(xanTupleKindP(actual)) && al_truthy(xanTupleKindP(expected)))) {
    return xanKindListCompatP(tail(actual), tail(expected));
  } else if ((al_truthy(xanValuesKindP(actual)) && al_truthy(xanValuesKindP(expected)))) {
    return xanKindListCompatP(tail(actual), tail(expected));
  } else if ((al_truthy(xanValuesKindP(actual)) && (xanProperListLen(tail(actual)) === 1n))) {
    return xanKindCompatP(head(tail(actual)), expected);
  } else if ((al_truthy(xanValuesKindP(expected)) && (xanProperListLen(tail(expected)) === 1n))) {
    return xanKindCompatP(actual, head(tail(expected)));
  } else if ((pairp(actual) &&
    al_eq(head(actual), sym("fn")) &&
    pairp(expected) &&
    al_eq(head(expected), sym("fn-eff")))) {
    return al_equal(tail(actual), tail(tail(expected)));
  } else {
    return null;
  }
}

/** True for an unvalidated (utd . K) kind. */
function xanUtdP(k) {
  return (pairp(k) && al_eq(head(k), sym("utd")));
}

/** Strip a top-level unvalidated wrapper, leaving validated kinds unchanged. */
function xanStripUtd(k) {
  if (al_truthy(xanUtdP(k))) {
    return tail(k);
  } else {
    return k;
  }
}

/** Kind of a value read from an unchecked position; opaque type parameters and 'any are left unchanged. */
function xanUtdKind(k) {
  if (((k === null) || al_eq(k, sym("any")) || al_truthy(xanUtdP(k)))) {
    return k;
  } else if ((pairp(k) && al_eq(head(k), sym("tparam")))) {
    return k;
  } else {
    return cons(sym("utd"), k);
  }
}

/** True for an unvalidated int, which may hold a BigInt, a float, nil or any other value at runtime. */
function xanUtdIntP(k) {
  return (al_truthy(xanUtdP(k)) ? al_eq(tail(k), sym("int")) : null);
}

/** True for a canonical bool, literal nil, or unvalidated bool, usable only in truthiness positions. */
function xanBoolishKindP(k) {
  return (
    al_eq(k, sym("bool"))
      ? true
      : (al_eq(k, sym("null")) ? true : (al_truthy(xanUtdP(k)) ? al_eq(tail(k), sym("bool")) : null))
  );
}

/** True for bool, (? bool), or any union/nullable containing bool, none of which are canonicalized at runtime boundaries (V-04). */
function xanBoolOrOptBoolP(k) {
  if (al_eq(k, sym("bool"))) {
    return true;
  } else if (al_truthy(xanOptKindP(k))) {
    return xanBoolOrOptBoolP(tail(k));
  } else if (al_truthy(xanUnionKindP(k))) {
    return xanKindListHasBoolP(tail(k));
  } else {
    return null;
  }
}

/** Unwrap a 1-arg (values T) kind to T while leaving multi-value (values T1 T2 ...) and non-values kinds intact. */
function xanUnwrapSingleVal(k) {
  if ((al_truthy(xanValuesKindP(k)) && (xanProperListLen(tail(k)) === 1n))) {
    return head(tail(k));
  } else {
    return k;
  }
}

/** True for a multi-value (values T1 T2 ...) kind with 2 or more slots. */
function xanMultiValuesKindP(k) {
  return (al_truthy(xanValuesKindP(k)) ? al_bool((xanProperListLen(tail(k)) >= 2n)) : null);
}

/** Pointwise runtime-guarded kind compatibility across equal-length lists of slot kinds. */
function xanKindGuardListCompatP(as, es, allowBool) {
  if (((as === null) && (es === null))) {
    return true;
  } else if (((as === null) || (es === null))) {
    return null;
  } else if (al_truthy(xanKindGuardCompatP(head(as), head(es), allowBool))) {
    return xanKindGuardListCompatP(tail(as), tail(es), allowBool);
  } else {
    return null;
  }
}

/**
 * Kind compatibility at a runtime-checked boundary (call arg, ctor/updater field, result): the guard re-validates
 * the top-level shape, so (utd . K) passes where K is expected; unvalidated bool/(? bool) pass only with allow-bool,
 * and unvalidated tuples or non-bool values into (? T) fail closed to prevent V-01/V-02/V-05 laundering.
 */
function xanKindGuardCompatP(actual, expected, allowBool) {
  if (al_truthy(xanKindCompatP(actual, expected))) {
    return true;
  } else if ((al_truthy(xanValuesKindP(actual)) && al_truthy(xanValuesKindP(expected)))) {
    return xanKindGuardListCompatP(tail(actual), tail(expected), allowBool);
  } else if ((al_truthy(xanValuesKindP(actual)) && (xanProperListLen(tail(actual)) === 1n))) {
    return xanKindGuardCompatP(head(tail(actual)), expected, allowBool);
  } else if ((al_truthy(xanValuesKindP(expected)) && (xanProperListLen(tail(expected)) === 1n))) {
    return xanKindGuardCompatP(actual, head(tail(expected)), allowBool);
  } else if ((al_truthy(xanUtdP(actual)) && (!al_truthy(xanUtdP(expected))))) {
    const inner = tail(actual);
    if (al_truthy(xanTupleKindP(inner))) {
      return null;
    } else if (al_truthy(xanOptKindP(expected))) {
      return (
        al_truthy(allowBool)
          ? (
            al_truthy(xanBoolOrOptBoolP(expected))
              ? (
                al_truthy((al_eq(inner, sym("bool")) ? true : xanBoolOrOptBoolP(inner)))
                  ? xanKindCompatP(inner, expected)
                  : null
              )
              : null
          )
          : null
      );
    } else if (al_truthy(xanUnionKindP(expected))) {
      return (
        al_truthy(allowBool)
          ? (
            al_truthy(xanBoolOrOptBoolP(expected))
              ? (
                al_truthy((al_eq(inner, sym("bool")) ? true : xanBoolOrOptBoolP(inner)))
                  ? xanKindCompatP(inner, expected)
                  : null
              )
              : null
          )
          : null
      );
    } else {
      return (
        al_truthy((al_truthy(allowBool) ? allowBool : al_bool((!(al_eq(inner, sym("bool")))))))
          ? xanKindCompatP(inner, expected)
          : null
      );
    }
  } else {
    return null;
  }
}

/**
 * First pass: collect type arities (tmap: sym -> arity) and raw type aliases (amap: sym -> (vec tparams target)),
 * rejecting case-insensitive duplicate type names across struct, data, and type declarations.
 */
function xanCollectTypeArities(forms, tmap, amap, anames, seenLow) {
  if ((forms === null)) {
    return cons(true, [tmap, amap, reverse(anames)]);
  } else {
    const f = head(forms);
    if ((pairp(f) && al_truthy(xanProperListP(f)) && symbolp(head(f)))) {
      const hd = head(f);
      if ((al_eq(hd, sym("struct")) || al_eq(hd, sym("defstruct")) || al_eq(hd, sym("data")))) {
        if ((xanProperListLen(f) < 2n)) {
          return cons(null, ("Malformed " + String(hd) + " declaration"));
        } else {
          const hdr = xanParseTypeHeader(head(tail(f)));
          if ((hdr === null)) {
            return xanErrCat("Malformed header in ", String(hd));
          } else {
            const tn = head(hdr);
            const tps = tail(hdr);
            const tlow = stringDowncase(String(tn));
            const ar = xanTmapEntry(tps);
            if ((al_truthy(xanSymBangP(tn)) ||
              al_truthy(xanHasSlashP(String(tn))) ||
              al_truthy(xanReservedOpP(tn)) ||
              al_truthy(xanBuiltinTypeNameP(tlow)))) {
              return cons(null, ("Cannot redefine reserved type/op '" + String(tn) + "'"));
            } else if ((tmap.has(tn) || seenLow.has(tlow))) {
              return cons(null, ("Duplicate type declaration '" + String(tn) + "'"));
            } else {
              return xanLetOk((_tc(xanValidateTparams(tps, (String(hd) + " " + String(tn)))))(), xanCollectTypeArities(tail(forms), mapPut(tmap, tn, ar), amap, anames, mapPut(seenLow, tlow, true)));
            }
          }
        }
      } else if (al_eq(hd, sym("type"))) {
        if ((!(xanProperListLen(f) === 3n))) {
          return cons(null, "Malformed type alias declaration");
        } else {
          const hdr = xanParseTypeHeader(head(tail(f)));
          if ((hdr === null)) {
            return cons(null, "Malformed header in type alias");
          } else {
            const tn = head(hdr);
            const tps = tail(hdr);
            const tlow = stringDowncase(String(tn));
            const ar = xanTmapEntry(tps);
            if ((al_truthy(xanSymBangP(tn)) ||
              al_truthy(xanHasSlashP(String(tn))) ||
              al_truthy(xanReservedOpP(tn)) ||
              al_truthy(xanBuiltinTypeNameP(tlow)))) {
              return cons(null, ("Cannot redefine reserved type/op '" + String(tn) + "'"));
            } else if ((tmap.has(tn) || seenLow.has(tlow))) {
              return cons(null, ("Duplicate type declaration '" + String(tn) + "'"));
            } else {
              return xanLetOk((_tc(xanValidateTparams(tps, ("type " + String(tn)))))(), xanCollectTypeArities(tail(forms), mapPut(tmap, tn, ar), mapPut(amap, tn, [tps, nth(2n, f)]), cons(tn, anames), mapPut(seenLow, tlow, true)));
            }
          }
        }
      } else {
        return xanCollectTypeArities(tail(forms), tmap, amap, anames, seenLow);
      }
    } else {
      return xanCollectTypeArities(tail(forms), tmap, amap, anames, seenLow);
    }
  }
}

/** Tail-recursively count AST nodes in a type expression up to a cap to prevent exponential alias blowup. */
function xanTypeNodeCountLoop(stk, cnt, cap) {
  if ((cnt > cap)) {
    return cnt;
  } else if ((stk === null)) {
    return cnt;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (pairp(e)) {
      return xanTypeNodeCountLoop(cons(head(e), cons(tail(e), rem)), al_wrap((cnt + 1n)), cap);
    } else {
      return xanTypeNodeCountLoop(rem, al_wrap((cnt + 1n)), cap);
    }
  }
}

/** Return true if a type expression stays within the 2048-node expansion size bound. */
function xanTypeSizeOkP(ty) {
  return al_bool((xanTypeNodeCountLoop([ty], 0n, 2048n) <= 2048n));
}

/** Substitute formal type parameters across a list of type expressions. */
function xanSubstTypeList(xs, subst, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xanSubstTypeList(tail(xs), subst, cons(xanSubstType(head(xs), subst), acc));
  }
}

/**
 * Substitute effect parameters inside a (fn ... eff) annotation, splicing a capability list and dropping a pure
 * argument, so instantiating an effect-parameterized alias rewrites !e to the effect actually supplied.
 */
function xanSubstEffList(xs, subst, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const e = head(xs);
    const r = (symbolp(e) ? al_map_get_or(subst, e, e) : e);
    if ((r === null)) {
      return xanSubstEffList(tail(xs), subst, acc);
    } else if ((pairp(r) && al_truthy(xanProperListP(r)))) {
      return xanSubstEffList(tail(xs), subst, xanRevAppend(r, acc));
    } else {
      return xanSubstEffList(tail(xs), subst, cons(r, acc));
    }
  }
}

/** Substitute effect parameters in a function type's effect annotation (a bare token or a capability list). */
function xanSubstEff(eff, subst) {
  if ((eff === null)) {
    return null;
  } else if (symbolp(eff)) {
    return al_map_get_or(subst, eff, eff);
  } else if ((pairp(eff) && al_truthy(xanProperListP(eff)))) {
    return xanSubstEffList(eff, subst, null);
  } else {
    return eff;
  }
}

/** Capture-avoiding substitution of type parameter bindings into a normalized alias target expression. */
function xanSubstType(ty, subst) {
  if (symbolp(ty)) {
    return al_map_get_or(subst, ty, ty);
  } else if ((pairp(ty) && al_truthy(xanProperListP(ty)) && symbolp(head(ty)))) {
    const hd = head(ty);
    const hs = stringDowncase(String(hd));
    const n = xanProperListLen(ty);
    if ((al_eq(hd, sym("__xan_nom")) || al_equal(hs, "struct"))) {
      return ty;
    } else if ((al_equal(hs, "?") && (n === 2n))) {
      return xanCollapseOptType(xanSubstType(head(tail(ty)), subst));
    } else if ((al_equal(hs, "or") && (n >= 3n))) {
      const sargs = xanSubstTypeList(tail(ty), subst, null);
      const nr = xanNormalizeOrType(sargs);
      if (al_truthy(head(nr))) {
        return tail(nr);
      } else {
        return cons(sym("or"), sargs);
      }
    } else if ((al_equal(hs, "fn") && ((n === 3n) || (n === 4n)) && al_truthy(xanProperListP(head(tail(ty)))))) {
      const ps = xanSubstTypeList(head(tail(ty)), subst, null);
      const rt = xanSubstType(nth(2n, ty), subst);
      if ((n === 4n)) {
        return [sym("fn"), ps, rt, xanSubstEff(nth(3n, ty), subst)];
      } else {
        return [sym("fn"), ps, rt];
      }
    } else {
      return cons(hd, xanSubstTypeList(tail(ty), subst, null));
    }
  } else {
    return ty;
  }
}

/** Normalize a list of type argument expressions against the alias DAG during cycle detection. */
function xanNormTypeExprList(xs, tmap, amap, tpSet, visiting, normMap, acc) {
  if ((xs === null)) {
    return cons(true, cons(reverse(acc), normMap));
  } else {
    return xanLetOk((r(xanNormTypeExpr(head(xs), tmap, amap, tpSet, visiting, normMap)))(), xanNormTypeExprList(tail(xs), tmap, amap, tpSet, visiting, tail(r), cons(head(r), acc)));
  }
}

/**
 * Expand all type alias references within a type expression while detecting alias cycles via DFS,
 * wrapping 0-arity nominal struct/data references in (__xan_nom S) so outer type parameters never capture them.
 */
function xanNormTypeExpr(ty, tmap, amap, tpSet, visiting, normMap) {
  if (symbolp(ty)) {
    if (((!(tpSet === null)) && tpSet.has(ty))) {
      return cons(true, cons(ty, normMap));
    } else if (amap.has(ty)) {
      return xanLetOk((nm1(xanNormOneAlias(ty, tmap, amap, visiting, normMap)))(), (() => {
        const narec = nm1.get(ty);
        const atps = al_at(narec, 0n);
        const anorm = al_at(narec, 1n);
        if ((!(atps === null))) {
          return cons(
            null,
            ("Type alias '" + String(ty) + "' expects " + String(xanProperListLen(atps)) + " type argument(s)")
          );
        } else {
          return cons(true, cons(anorm, nm1));
        }
      })());
    } else if (((!(tmap === null)) && tmap.has(ty) && (xanTmapArity(tmap, ty) === 0n))) {
      return cons(true, cons([sym("__xan_nom"), ty], normMap));
    } else {
      return cons(true, cons(ty, normMap));
    }
  } else if ((pairp(ty) && al_truthy(xanProperListP(ty)) && symbolp(head(ty)))) {
    const hd = head(ty);
    const hs = stringDowncase(String(hd));
    const args = tail(ty);
    const n = xanProperListLen(ty);
    if ((al_equal(hs, "?") && (n === 2n))) {
      return xanLetOk((ir(xanNormTypeExpr(head(args), tmap, amap, tpSet, visiting, normMap)))(), cons(true, cons(xanCollapseOptType(head(ir)), tail(ir))));
    } else if ((al_equal(hs, "or") && (n >= 3n))) {
      return xanLetOk((ar(xanNormTypeExprList(args, tmap, amap, tpSet, visiting, normMap, null)))(nr(xanNormalizeOrType(head(ar)))), cons(true, cons(nr, tail(ar))));
    } else if ((al_equal(hs, "fn") && ((n === 3n) || (n === 4n)) && al_truthy(xanProperListP(head(args))))) {
      return xanLetOk((pr(xanNormTypeExprList(head(args), tmap, amap, tpSet, visiting, normMap, null)))(rr(xanNormTypeExpr(head(tail(args)), tmap, amap, tpSet, visiting, tail(pr)))), cons(
        true,
        cons(
          ((n === 4n) ? [sym("fn"), head(pr), head(rr), nth(3n, ty)] : [sym("fn"), head(pr), head(rr)]),
          tail(rr)
        )
      ));
    } else if ((al_equal(hs, "struct") && (n === 2n) && symbolp(head(args)))) {
      return xanLetOk((sr(xanNormTypeExpr(head(args), tmap, amap, null, visiting, normMap)))(), (() => {
        const sraw = head(sr);
        const sarg = (
          (pairp(sraw) && (xanProperListLen(sraw) === 2n) && al_eq(head(sraw), sym("__xan_nom")))
            ? head(tail(sraw))
            : sraw
        );
        return cons(true, cons([sym("struct"), sarg], tail(sr)));
      })());
    } else if (amap.has(hd)) {
      return xanLetOk((nm1(xanNormOneAlias(hd, tmap, amap, visiting, normMap)))(ar(xanNormTypeExprList(args, tmap, amap, tpSet, visiting, nm1, null))), (() => {
        const expArgs = head(ar);
        const nm2 = tail(ar);
        const narec = nm2.get(hd);
        const atps = al_at(narec, 0n);
        const anorm = al_at(narec, 1n);
        if ((!(xanProperListLen(expArgs) === xanProperListLen(atps)))) {
          return cons(null, ("Type alias '" + String(hd) + "' arity mismatch"));
        } else {
          const inst = xanSubstType(anorm, xanBindTparams(atps, expArgs, new Map()));
          if ((!al_truthy(xanTypeSizeOkP(inst)))) {
            return cons(null, ("Type alias expansion size limit exceeded for '" + String(hd) + "'"));
          } else {
            return cons(true, cons(inst, nm2));
          }
        }
      })());
    } else {
      return xanLetOk((ar(xanNormTypeExprList(args, tmap, amap, tpSet, visiting, normMap, null)))(), cons(true, cons(cons(hd, head(ar)), tail(ar))));
    }
  } else {
    return cons(true, cons(ty, normMap));
  }
}

/** Normalize one type alias via memoized DFS, rejecting direct, mutual, parameterized, and nested cycles. */
function xanNormOneAlias(an, tmap, amap, visiting, normMap) {
  if (visiting.has(an)) {
    return cons(null, ("Cyclic type alias involving '" + String(an) + "'"));
  } else if (normMap.has(an)) {
    return cons(true, normMap);
  } else {
    const arec = amap.get(an);
    const tps = al_at(arec, 0n);
    const target = al_at(arec, 1n);
    const tpSet = xanModBindSyms(tps, new Map());
    return xanLetOk((er(xanNormTypeExpr(target, tmap, amap, tpSet, mapPut(visiting, an, true), normMap)))(), (() => {
      const ntgt = head(er);
      const nm1 = tail(er);
      if ((!al_truthy(xanTypeSizeOkP(ntgt)))) {
        return cons(null, ("Type alias expansion size limit exceeded for '" + String(an) + "'"));
      } else if ((!(al_truthy(xanTypeExprExpandedP(ntgt, tmap, tpSet, tpSet, true))))) {
        return cons(null, ("Invalid expanded target type in type alias '" + String(an) + "': " + String(ntgt)));
      } else {
        return cons(true, mapPut(nm1, an, [tps, ntgt]));
      }
    })());
  }
}

/** Verify syntactic well-formedness and arity of every declared type alias target before DAG normalization. */
function xanCheckAliasTargets(anames, tmap, amap) {
  if ((anames === null)) {
    return cons(true, null);
  } else {
    const an = head(anames);
    const arec = amap.get(an);
    const tps = al_at(arec, 0n);
    const target = al_at(arec, 1n);
    const tpSet = xanModBindSyms(tps, new Map());
    if ((!(al_truthy(xanTypeExprP(target, tmap, tpSet, tpSet, true))))) {
      return cons(null, ("Invalid target type in type alias '" + String(an) + "': " + String(target)));
    } else {
      return xanCheckAliasTargets(tail(anames), tmap, amap);
    }
  }
}

/** Normalize all declared type aliases into an alias-free DAG map, rejecting any cycle. */
function xanNormAllAliases(anames, tmap, amap, normMap) {
  if ((anames === null)) {
    return cons(true, normMap);
  } else {
    return xanLetOk((nm1(xanNormOneAlias(head(anames), tmap, amap, new Map(), normMap)))(), xanNormAllAliases(tail(anames), tmap, amap, nm1));
  }
}

/** Validate all type alias targets, reject all cycles, and return the normalized alias-expansion map. */
function xanValidateAndNormAliases(anames, tmap, amap) {
  if ((anames === null)) {
    return cons(true, new Map());
  } else {
    return xanLetOk((_chk(xanCheckAliasTargets(anames, tmap, amap)))(), xanNormAllAliases(anames, tmap, amap, new Map()));
  }
}

/** Expand normalized type aliases across a list of type expressions. */
function xanExpandTypeList(xs, normAmap, tpSet, acc) {
  if ((xs === null)) {
    return cons(true, reverse(acc));
  } else {
    return xanLetOk((r(xanExpandType(head(xs), normAmap, tpSet)))(), xanExpandTypeList(tail(xs), normAmap, tpSet, cons(r, acc)));
  }
}

/** Expand all normalized type aliases in a type expression with capture-avoiding substitution and size cap. */
function xanExpandType(ty, normAmap, tpSet) {
  if (symbolp(ty)) {
    if (((!(tpSet === null)) && tpSet.has(ty))) {
      return cons(true, ty);
    } else if (normAmap.has(ty)) {
      const narec = normAmap.get(ty);
      const atps = al_at(narec, 0n);
      const anorm = al_at(narec, 1n);
      if ((!(atps === null))) {
        return cons(
          null,
          ("Type alias '" + String(ty) + "' expects " + String(xanProperListLen(atps)) + " type argument(s)")
        );
      } else {
        return cons(true, anorm);
      }
    } else {
      return cons(true, ty);
    }
  } else if ((pairp(ty) && al_truthy(xanProperListP(ty)) && symbolp(head(ty)))) {
    const hd = head(ty);
    const hs = stringDowncase(String(hd));
    const args = tail(ty);
    const n = xanProperListLen(ty);
    if (al_eq(hd, sym("__xan_nom"))) {
      return cons(true, ty);
    } else if ((al_equal(hs, "?") && (n === 2n))) {
      return xanLetOk((ir(xanExpandType(head(args), normAmap, tpSet)))(), cons(true, xanCollapseOptType(ir)));
    } else if ((al_equal(hs, "or") && (n >= 3n))) {
      return xanLetOk((eargs(xanExpandTypeList(args, normAmap, tpSet, null)))(nr(xanNormalizeOrType(eargs))), cons(true, nr));
    } else if ((al_equal(hs, "fn") && ((n === 3n) || (n === 4n)) && al_truthy(xanProperListP(head(args))))) {
      return xanLetOk((pr(xanExpandTypeList(head(args), normAmap, tpSet, null)))(rr(xanExpandType(head(tail(args)), normAmap, tpSet))), cons(true, ((n === 4n) ? [sym("fn"), pr, rr, nth(3n, ty)] : [sym("fn"), pr, rr])));
    } else if ((al_equal(hs, "struct") && (n === 2n) && symbolp(head(args)))) {
      return xanLetOk((sr(xanExpandType(head(args), normAmap, null)))(), (() => {
        const sarg = (
          (pairp(sr) && (xanProperListLen(sr) === 2n) && al_eq(head(sr), sym("__xan_nom")))
            ? head(tail(sr))
            : sr
        );
        return cons(true, [sym("struct"), sarg]);
      })());
    } else if (normAmap.has(hd)) {
      return xanLetOk((expArgs(xanExpandTypeList(args, normAmap, tpSet, null)))(), (() => {
        const narec = normAmap.get(hd);
        const atps = al_at(narec, 0n);
        const anorm = al_at(narec, 1n);
        if ((!(xanProperListLen(expArgs) === xanProperListLen(atps)))) {
          return cons(null, ("Type alias '" + String(hd) + "' arity mismatch"));
        } else {
          const inst = xanSubstType(anorm, xanBindTparams(atps, expArgs, new Map()));
          if ((!al_truthy(xanTypeSizeOkP(inst)))) {
            return cons(null, ("Type alias expansion size limit exceeded for '" + String(hd) + "'"));
          } else {
            return cons(true, inst);
          }
        }
      })());
    } else {
      return xanLetOk((expArgs(xanExpandTypeList(args, normAmap, tpSet, null)))(), cons(true, cons(hd, expArgs)));
    }
  } else {
    return cons(true, ty);
  }
}

/** Return true if a type expression is a length-indexed vector form such as (i64-vec N), (!u8-vec N) or (vec T N). */
function xanTylenIndexedP(ty) {
  return (
    pairp(ty)
      ? (
        al_truthy(xanProperListP(ty))
          ? (
            symbolp(head(ty))
              ? (() => {
                const bs = xanUnbangTypeStr(head(ty));
                const n = xanProperListLen(tail(ty));
                return al_or(
                  (al_equal(bs, "vec") ? ((n === 2n) ? xanTylenLitP(nth(2n, ty)) : null) : null),
                  () => (al_truthy(xanPackedVecBaseP(bs)) ? ((n === 1n) ? xanTylenLitP(head(tail(ty))) : null) : null)
                );
              })()
              : null
          )
          : null
      )
      : null
  );
}

/** Walk every cons cell of a type expression looking for a length index the verifier would not discharge. */
function xanTylenFreeLoop(stk) {
  if ((stk === null)) {
    return true;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if ((!pairp(e))) {
      return xanTylenFreeLoop(rem);
    } else if (al_truthy(xanTylenIndexedP(e))) {
      return null;
    } else {
      return xanTylenFreeLoop(cons(head(e), cons(tail(e), rem)));
    }
  }
}

/**
 * Recognize a length index whose base carries no modelled length builtin, which today is exactly the float-lane
 * packed vectors (`(f64-vec N)`, `(f32-vec N)`, and their `!`-unique spellings). The verifier models no float lanes,
 * so such an index can never become a checked obligation and must fail closed instead of passing vacuously.
 */
function xanTylenUnmodelledP(ty) {
  return (
    al_truthy(xanTylenIndexedP(ty))
      ? al_bool((xanTylenLenOp(xanUnbangTypeStr(head(ty))) === null))
      : null
  );
}

/**
 * Walk every cons cell of a type expression looking for a length index on unmodelled float lanes, so the rejection
 * names its real cause instead of the generic unchecked-index message.
 */
function xanTylenUnmodelledLoop(stk) {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if ((!pairp(e))) {
      return xanTylenUnmodelledLoop(rem);
    } else if (al_truthy(xanTylenUnmodelledP(e))) {
      return true;
    } else {
      return xanTylenUnmodelledLoop(cons(head(e), cons(tail(e), rem)));
    }
  }
}

/** True when a type expression nowhere carries a length index the verifier cannot model. */
function xanTylenModelledOkP(ty) {
  return al_bool((xanTylenUnmodelledLoop([ty]) === null));
}

/**
 * Enforce that a length index appears only where the verifier turns it into a checked obligation: the top level of
 * a parameter type (implicit requires) or of a def return type (implicit ensures), and only on a base whose length
 * the verifier models. Everywhere else it fails closed, so no field, variant, binder, nested annotation or
 * unmodelled float lane can assert a length nothing proves. In an effectful signature the index is inert:
 * effectful bodies raise no VCs and pure code cannot call them, so nothing assumes it.
 */
function xanTylenPosOkP(ty, allowTop) {
  if ((al_truthy(allowTop) &&
    al_truthy(xanTylenIndexedP(ty)) &&
    (!al_truthy(xanTylenUnmodelledP(ty))))) {
    return xanTylenFreeLoop([tail(ty)]);
  } else {
    return xanTylenFreeLoop([ty]);
  }
}

/**
 * Validate a raw value-position type expression (forbidding top-level (values ...)), expand aliases, and re-validate,
 * admitting a top-level length index only where the caller discharges it.
 */
function xanResolveTypeExprIn(ty, tmap, normAmap, tpSet, epSet, ctx, allowLen) {
  if ((!(al_truthy(xanTypeExprP(ty, tmap, tpSet, epSet, null))))) {
    return cons(null, ("Invalid type in " + ctx + ": " + String(ty)));
  } else {
    return xanLetOk((exp(xanExpandType(ty, normAmap, tpSet)))(), ((!(al_truthy(xanTypeExprExpandedP(exp, tmap, tpSet, epSet, null)))) ? cons(null, ("Invalid expanded type in " + ctx + ": " + String(exp))) : ((!al_truthy(xanTylenModelledOkP(exp))) ? cons(null, ("Unmodelled float-lane length index in " + ctx + ": " + String(exp))) : ((!(al_truthy(xanTylenPosOkP(exp, allowLen)))) ? cons(null, ("Unchecked vector length index in " + ctx + ": " + String(exp))) : cons(true, exp)))));
  }
}

/** Validate a value-position type expression, rejecting every length index because nothing discharges it here. */
function xanResolveTypeExpr(ty, tmap, normAmap, tpSet, epSet, ctx) {
  return xanResolveTypeExprIn(ty, tmap, normAmap, tpSet, epSet, ctx, null);
}

/** Validate a function parameter type, where a top-level length index becomes an implicit requires. */
function xanResolveParamTypeExpr(ty, tmap, normAmap, tpSet, epSet, ctx) {
  return xanResolveTypeExprIn(ty, tmap, normAmap, tpSet, epSet, ctx, true);
}

/**
 * Validate a raw return-position type expression (permitting top-level (values ...)), expand aliases, and re-validate,
 * admitting a top-level length index only where the caller discharges it.
 */
function xanResolveRetTypeExprIn(ty, tmap, normAmap, tpSet, epSet, ctx, allowLen) {
  if ((!(al_truthy(xanTypeExprP(ty, tmap, tpSet, epSet, true))))) {
    return cons(null, ("Invalid return type in " + ctx + ": " + String(ty)));
  } else {
    return xanLetOk((exp(xanExpandType(ty, normAmap, tpSet)))(), ((!(al_truthy(xanTypeExprExpandedP(exp, tmap, tpSet, epSet, true)))) ? cons(null, ("Invalid expanded return type in " + ctx + ": " + String(exp))) : ((!al_truthy(xanTylenModelledOkP(exp))) ? cons(null, ("Unmodelled float-lane length index in " + ctx + ": " + String(exp))) : ((!(al_truthy(xanTylenPosOkP(exp, allowLen)))) ? cons(null, ("Unchecked vector length index in " + ctx + ": " + String(exp))) : cons(true, exp)))));
  }
}

/** Validate a return-position type expression, rejecting every length index because nothing discharges it here. */
function xanResolveRetTypeExpr(ty, tmap, normAmap, tpSet, epSet, ctx) {
  return xanResolveRetTypeExprIn(ty, tmap, normAmap, tpSet, epSet, ctx, null);
}

/** Validate a def/defun return type, where a top-level length index becomes an implicit ensures on result. */
function xanResolveDefRetTypeExpr(ty, tmap, normAmap, tpSet, epSet, ctx) {
  return xanResolveRetTypeExprIn(ty, tmap, normAmap, tpSet, epSet, ctx, true);
}

/** Verify that a list of binder/parameter/type-param symbols contains only valid, non-duplicate identifiers. */
function xanCheckUniqueSyms(syms, seen, ctx) {
  if ((syms === null)) {
    return cons(true, null);
  } else {
    const s = head(syms);
    if (((!symbolp(s)) || (s === null) || al_eq(s, true))) {
      return cons(null, ("Invalid binder in " + ctx + ": " + String(s)));
    } else if (seen.has(s)) {
      return cons(null, ("Duplicate binder '" + String(s) + "' in " + ctx));
    } else {
      return xanCheckUniqueSyms(tail(syms), mapPut(seen, s, true), ctx);
    }
  }
}

/** Parse and validate (name type) field specifications for a struct or ADT variant, expanding type aliases. */
function xanParseFieldSpecs(fs, tmap, normAmap, tpSet, ctx, seen, acc) {
  if ((fs === null)) {
    return cons(true, reverse(acc));
  } else {
    const f = head(fs);
    if ((!(pairp(f) &&
      (xanProperListLen(f) === 2n) &&
      symbolp(head(f)) &&
      (!(head(f) === null)) &&
      (!(al_eq(head(f), true)))))) {
      return xanErrCat("Malformed field spec in ", ctx);
    } else {
      const fnm = head(f);
      const fty = head(tail(f));
      if (seen.has(fnm)) {
        return cons(null, ("Duplicate field '" + String(fnm) + "' in " + ctx));
      } else {
        return xanLetOk((ef(xanResolveTypeExpr(fty, tmap, normAmap, tpSet, tpSet, ctx)))(), xanParseFieldSpecs(tail(fs), tmap, normAmap, tpSet, ctx, mapPut(seen, fnm, true), cons(cons(fnm, ef), acc)));
      }
    }
  }
}

/** Parse ADT variant declarations, checking uniqueness, builtin shadowing, and alias-expanded field types. */
function xanParseDataVariants(dname, vs, tmap, normAmap, tpSet, vmap, acc) {
  if ((vs === null)) {
    return cons(true, cons(reverse(acc), vmap));
  } else {
    const v = head(vs);
    if ((symbolp(v) && (!(v === null)) && (!(al_eq(v, true))))) {
      if (al_truthy(xanReservedOpP(v))) {
        return cons(null, ("Data variant cannot shadow builtin '" + String(v) + "'"));
      } else if (vmap.has(v)) {
        return cons(null, ("Duplicate data variant '" + String(v) + "'"));
      } else {
        const vrec = [dname, v, null];
        return xanParseDataVariants(dname, tail(vs), tmap, normAmap, tpSet, mapPut(vmap, v, vrec), cons(cons(v, null), acc));
      }
    } else if ((pairp(v) &&
      al_truthy(xanProperListP(v)) &&
      symbolp(head(v)) &&
      (!(head(v) === null)) &&
      (!(al_eq(head(v), true))))) {
      const vn = head(v);
      if (al_truthy(xanReservedOpP(vn))) {
        return cons(null, ("Data variant cannot shadow builtin '" + String(vn) + "'"));
      } else if (vmap.has(vn)) {
        return cons(null, ("Duplicate data variant '" + String(vn) + "'"));
      } else {
        return xanLetOk((fr(xanParseFieldSpecs(tail(v), tmap, normAmap, tpSet, ("variant " + String(vn)), new Map(), null)))(), (() => {
          const vrec = [dname, vn, fr];
          return xanParseDataVariants(dname, tail(vs), tmap, normAmap, tpSet, mapPut(vmap, vn, vrec), cons(cons(vn, fr), acc));
        })());
      }
    } else {
      return xanErrCat("Malformed variant in data ", String(dname));
    }
  }
}

/** Detect cyclic struct definitions (struct A -> struct B -> struct A), respecting bound type parameters and __xan_nom refs. */
function xanTypeStructRefs(ty, smap, tpSet, acc) {
  if (symbolp(ty)) {
    if ((((tpSet === null) || (!tpSet.has(ty))) && smap.has(ty))) {
      return cons(ty, acc);
    } else {
      return acc;
    }
  } else if ((pairp(ty) && al_truthy(xanProperListP(ty)))) {
    const hd = head(ty);
    if ((symbolp(hd) && (al_eq(hd, sym("__xan_nom")) || al_equal(stringDowncase(String(hd)), "struct")))) {
      return xanTypeStructRefsList(tail(ty), smap, null, acc);
    } else if ((symbolp(hd) &&
      al_equal(stringDowncase(String(hd)), "fn") &&
      ((xanProperListLen(ty) === 3n) || (xanProperListLen(ty) === 4n)) &&
      al_truthy(xanProperListP(head(tail(ty)))))) {
      return xanTypeStructRefs(nth(2n, ty), smap, tpSet, xanTypeStructRefsList(head(tail(ty)), smap, tpSet, acc));
    } else {
      const acc1 = ((symbolp(hd) && smap.has(hd)) ? cons(hd, acc) : acc);
      return xanTypeStructRefsList(tail(ty), smap, tpSet, acc1);
    }
  } else {
    return acc;
  }
}

/** Collect struct names referenced across a list of type expressions for cycle detection. */
function xanTypeStructRefsList(xs, smap, tpSet, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return xanTypeStructRefsList(tail(xs), smap, tpSet, xanTypeStructRefs(head(xs), smap, tpSet, acc));
  }
}

/** Collect all struct names referenced in a struct's field types. */
function xanStructFieldsRefs(fields, smap, tpSet, acc) {
  if ((fields === null)) {
    return acc;
  } else {
    return xanStructFieldsRefs(tail(fields), smap, tpSet, xanTypeStructRefs(tail(head(fields)), smap, tpSet, acc));
  }
}

/** DFS cycle detector rejecting mutually recursive or self-referential struct definitions. */
function xanCheckStructCycleDfs(sn, smap, visiting, visited) {
  if (visiting.has(sn)) {
    return cons(null, ("Cyclic struct definition involving '" + String(sn) + "'"));
  } else if (visited.has(sn)) {
    return cons(true, visited);
  } else {
    const srec = smap.get(sn);
    const tpSet = xanModBindSyms(al_at(srec, 0n), new Map());
    const refs = xanStructFieldsRefs(al_at(srec, 1n), smap, tpSet, null);
    return xanCheckStructCycleRefs(refs, smap, mapPut(visiting, sn, true), visited, sn);
  }
}

/** Traverse outgoing struct-type reference edges during struct cycle DFS. */
function xanCheckStructCycleRefs(refs, smap, visiting, visited, cur) {
  if ((refs === null)) {
    return cons(true, mapPut(visited, cur, true));
  } else {
    return xanLetOk((r(xanCheckStructCycleDfs(head(refs), smap, visiting, visited)))(), xanCheckStructCycleRefs(tail(refs), smap, visiting, r, cur));
  }
}

/** Verify that no struct definition in the program participates in a value-type cycle. */
function xanCheckAllStructCycles(snames, smap, visited) {
  if ((snames === null)) {
    return cons(true, null);
  } else {
    return xanLetOk((r(xanCheckStructCycleDfs(head(snames), smap, new Map(), visited)))(), xanCheckAllStructCycles(tail(snames), smap, r));
  }
}

/** Parse a single trailing &rest parameter (bare xs, typed (xs (list T)), or refined (xs (list T) pred)) for def/defun. */
function xanParseRestParam(tail_2, tmap, normAmap, tpSet, epSet, ctx, seen, names, types, hasT, reqs) {
  if (((tail_2 === null) || (!pairp(tail_2)) || (!(tail(tail_2) === null)))) {
    return cons(null, ("Malformed &rest parameter in " + ctx + ": expected exactly one trailing parameter"));
  } else {
    const p = head(tail_2);
    if (symbolp(p)) {
      if (((p === null) || al_eq(p, true) || al_truthy(xanRestKwP(p)))) {
        return xanErrCat("Invalid &rest parameter name in ", ctx);
      } else if (seen.has(p)) {
        return cons(null, ("Duplicate parameter '" + String(p) + "' in " + ctx));
      } else {
        return cons(true, [reverse(cons(p, names)), reverse(cons(null, types)), hasT, reverse(reqs), true]);
      }
    } else if ((pairp(p) &&
      ((xanProperListLen(p) === 2n) || (xanProperListLen(p) === 3n)) &&
      symbolp(head(p)) &&
      (!(head(p) === null)) &&
      (!(al_eq(head(p), true))) &&
      (!al_truthy(xanRestKwP(head(p)))))) {
      const pn = head(p);
      const pt = head(tail(p));
      if (seen.has(pn)) {
        return cons(null, ("Duplicate parameter '" + String(pn) + "' in " + ctx));
      } else {
        return xanLetOk((ept(xanResolveTypeExpr(pt, tmap, normAmap, tpSet, epSet, ctx)))(), (
          (!al_truthy(xanRestTypeValidP(ept)))
            ? cons(
              null,
              ("Invalid &rest parameter type for '" + String(pn) + "' in " + ctx + ": expected list or (list T), got " + String(ept))
            )
            : (() => {
              const nreqs = ((xanProperListLen(p) === 3n) ? cons(nth(2n, p), reqs) : reqs);
              return cons(true, [reverse(cons(pn, names)), reverse(cons(ept, types)), true, reverse(nreqs), true]);
            })()
        ));
      }
    } else {
      return xanErrCat("Malformed &rest parameter spec in ", ctx);
    }
  }
}

/**
 * Parse parameters (with optional inline type, inline refinement, and trailing &rest), expanding type aliases.
 * Returns (cons t (vec pnames ptypes has-typed inline-reqs has-rest))
 */
function xanParseParams(ps, tmap, normAmap, tpSet, epSet, ctx, seen, names, types, hasT, reqs) {
  if ((ps === null)) {
    return cons(true, [reverse(names), reverse(types), hasT, reverse(reqs), null]);
  } else if ((!pairp(ps))) {
    return xanErrCat("Malformed parameter list in ", ctx);
  } else {
    const p = head(ps);
    if (al_truthy(xanRestKwP(p))) {
      return xanParseRestParam(tail(ps), tmap, normAmap, tpSet, epSet, ctx, seen, names, types, hasT, reqs);
    } else if (symbolp(p)) {
      if (((p === null) || al_eq(p, true))) {
        return xanErrCat("Invalid parameter name in ", ctx);
      } else if (seen.has(p)) {
        return cons(null, ("Duplicate parameter '" + String(p) + "' in " + ctx));
      } else {
        return xanParseParams(tail(ps), tmap, normAmap, tpSet, epSet, ctx, mapPut(seen, p, true), cons(p, names), cons(null, types), hasT, reqs);
      }
    } else if ((pairp(p) &&
      ((xanProperListLen(p) === 2n) || (xanProperListLen(p) === 3n)) &&
      symbolp(head(p)) &&
      (!(head(p) === null)) &&
      (!(al_eq(head(p), true))) &&
      (!al_truthy(xanRestKwP(head(p)))))) {
      const pn = head(p);
      const pt = head(tail(p));
      if (seen.has(pn)) {
        return cons(null, ("Duplicate parameter '" + String(pn) + "' in " + ctx));
      } else {
        return xanLetOk((ept(xanResolveParamTypeExpr(pt, tmap, normAmap, tpSet, epSet, ctx)))(), (() => {
          const nreqs = ((xanProperListLen(p) === 3n) ? cons(nth(2n, p), reqs) : reqs);
          return xanParseParams(tail(ps), tmap, normAmap, tpSet, epSet, ctx, mapPut(seen, pn, true), cons(pn, names), cons(ept, types), true, nreqs);
        })());
      }
    } else {
      return xanErrCat("Malformed parameter spec in ", ctx);
    }
  }
}

/** Resolve annotations now, retaining them on binders for the symbolic RHS check. */
function xanNormLetBinds(binds, tmap, normAmap, tpSet, epSet, ctx, acc) {
  if ((binds === null)) {
    return cons(true, reverse(acc));
  } else if ((!pairp(binds))) {
    return xanErrCat("Malformed let bindings in ", ctx);
  } else {
    const b = head(binds);
    const lp = ((pairp(b) && (xanProperListLen(b) === 2n)) ? xanLetLhsParts(head(b)) : null);
    if ((lp === null)) {
      return xanErrCat("Malformed let binding in ", ctx);
    } else {
      return xanLetOk((nlhs(
        (
          symbolp(head(b))
            ? cons(true, head(lp))
            : xanLetOk((ty(xanResolveTypeExpr(tail(lp), tmap, normAmap, tpSet, epSet, ctx)))(), cons(true, [head(lp), ty]))
        )
      ))(nrhs(xanNormLetExpr(head(tail(b)), tmap, normAmap, tpSet, epSet, ctx))), xanNormLetBinds(tail(binds), tmap, normAmap, tpSet, epSet, ctx, cons([nlhs, nrhs], acc)));
    }
  }
}

/** Resolve annotations on typed let/let* /par-let bindings across a list of expressions. */
function xanNormLetList(xs, tmap, normAmap, tpSet, epSet, ctx, acc) {
  if ((xs === null)) {
    return cons(true, reverse(acc));
  } else {
    return xanLetOk((r(xanNormLetExpr(head(xs), tmap, normAmap, tpSet, epSet, ctx)))(), xanNormLetList(tail(xs), tmap, normAmap, tpSet, epSet, ctx, cons(r, acc)));
  }
}

/** Resolve annotations on typed let bindings inside cond clauses. */
function xanNormLetCond(cls, tmap, normAmap, tpSet, epSet, ctx, acc) {
  if ((cls === null)) {
    return cons(true, reverse(acc));
  } else {
    const cl = head(cls);
    if ((pairp(cl) && al_truthy(xanProperListP(cl)))) {
      return xanLetOk((r(xanNormLetList(cl, tmap, normAmap, tpSet, epSet, ctx, null)))(), xanNormLetCond(tail(cls), tmap, normAmap, tpSet, epSet, ctx, cons(r, acc)));
    } else {
      return xanNormLetCond(tail(cls), tmap, normAmap, tpSet, epSet, ctx, cons(cl, acc));
    }
  }
}

/** Resolve annotations on typed let bindings inside case clause bodies while preserving literal keys. */
function xanNormLetCase(cls, tmap, normAmap, tpSet, epSet, ctx, acc) {
  if ((cls === null)) {
    return cons(true, reverse(acc));
  } else {
    const cl = head(cls);
    if ((pairp(cl) && al_truthy(xanProperListP(cl)) && pairp(tail(cl)))) {
      return xanLetOk((r(xanNormLetList(tail(cl), tmap, normAmap, tpSet, epSet, ctx, null)))(), xanNormLetCase(tail(cls), tmap, normAmap, tpSet, epSet, ctx, cons(cons(head(cl), r), acc)));
    } else {
      return xanNormLetCase(tail(cls), tmap, normAmap, tpSet, epSet, ctx, cons(cl, acc));
    }
  }
}

/** Resolve annotations on typed let bindings inside match :when guards and clause bodies while preserving patterns. */
function xanNormLetMatch(cls, tmap, normAmap, tpSet, epSet, ctx, acc) {
  if ((cls === null)) {
    return cons(true, reverse(acc));
  } else {
    const cl = head(cls);
    const sr = xanSplitMatchClause(cl);
    if ((al_at(sr, 0n) === null)) {
      return xanNormLetMatch(tail(cls), tmap, normAmap, tpSet, epSet, ctx, cons(cl, acc));
    } else {
      return xanLetOk((ng(
        (
          al_truthy(al_at(sr, 2n))
            ? xanNormLetExpr(al_at(sr, 3n), tmap, normAmap, tpSet, epSet, ctx)
            : cons(true, null)
        )
      ))(nb(xanNormLetList(al_at(sr, 4n), tmap, normAmap, tpSet, epSet, ctx, null))), (() => {
        const ncl = (
          al_truthy(al_at(sr, 2n))
            ? cons(al_at(sr, 1n), cons(sym(":when"), cons(ng, nb)))
            : cons(al_at(sr, 1n), nb)
        );
        return xanNormLetMatch(tail(cls), tmap, normAmap, tpSet, epSet, ctx, cons(ncl, acc));
      })());
    }
  }
}

/** Recursively resolve typed let/let* /par-let binding annotations in an expression, skipping quotes/patterns. */
function xanNormLetExpr(expr, tmap, normAmap, tpSet, epSet, ctx) {
  if ((!(pairp(expr) && al_truthy(xanProperListP(expr))))) {
    return cons(true, expr);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((!symbolp(hd))) {
      return xanNormLetList(expr, tmap, normAmap, tpSet, epSet, ctx, null);
    } else if ((al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")) || al_eq(hd, sym("__xan_float")))) {
      return cons(true, expr);
    } else if (((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) && pairp(args))) {
      return xanLetOk((nb(xanNormLetBinds(head(args), tmap, normAmap, tpSet, epSet, ctx, null)))(nbody(xanNormLetList(tail(args), tmap, normAmap, tpSet, epSet, ctx, null))), cons(true, cons(hd, cons(nb, nbody))));
    } else if (((al_eq(hd, sym("bind")) || al_eq(hd, sym("mv-let"))) && pairp(args) && pairp(tail(args)))) {
      return xanLetOk((np(xanNormLetExpr(head(tail(args)), tmap, normAmap, tpSet, epSet, ctx)))(nbody(xanNormLetList(tail(tail(args)), tmap, normAmap, tpSet, epSet, ctx, null))), cons(true, cons(hd, cons(head(args), cons(np, nbody)))));
    } else if ((al_eq(hd, sym("cond")) && pairp(args))) {
      return xanLetOk((nc(xanNormLetCond(args, tmap, normAmap, tpSet, epSet, ctx, null)))(), cons(true, cons(hd, nc)));
    } else if ((al_eq(hd, sym("case")) && pairp(args))) {
      return xanLetOk((ns(xanNormLetExpr(head(args), tmap, normAmap, tpSet, epSet, ctx)))(nc(xanNormLetCase(tail(args), tmap, normAmap, tpSet, epSet, ctx, null))), cons(true, cons(hd, cons(ns, nc))));
    } else if ((al_eq(hd, sym("match")) && pairp(args))) {
      return xanLetOk((ns(xanNormLetExpr(head(args), tmap, normAmap, tpSet, epSet, ctx)))(nc(xanNormLetMatch(tail(args), tmap, normAmap, tpSet, epSet, ctx, null))), cons(true, cons(hd, cons(ns, nc))));
    } else if ((al_eq(hd, sym("lambda")) && pairp(args))) {
      if ((pairp(tail(args)) && al_truthy(xanArrowSymP(head(tail(args)))) && pairp(tail(tail(args))))) {
        return xanLetOk((nbody(xanNormLetList(tail(tail(tail(args))), tmap, normAmap, tpSet, epSet, ctx, null)))(), cons(true, cons(hd, cons(head(args), cons(head(tail(args)), cons(nth(2n, args), nbody))))));
      } else {
        return xanLetOk((nbody(xanNormLetList(tail(args), tmap, normAmap, tpSet, epSet, ctx, null)))(), cons(true, cons(hd, cons(head(args), nbody))));
      }
    } else {
      return xanLetOk((na(xanNormLetList(args, tmap, normAmap, tpSet, epSet, ctx, null)))(), cons(true, cons(hd, na)));
    }
  }
}

/** Parse contract clauses (requires / ensures / decreases) before function body */
function xanParseClauses(rest, reqs, ens, decs) {
  if ((rest === null)) {
    return [reverse(reqs), reverse(ens), reverse(decs), null];
  } else {
    const f = head(rest);
    if ((pairp(f) && al_truthy(xanProperListP(f)) && symbolp(head(f)))) {
      if (al_eq(head(f), sym("requires"))) {
        return xanParseClauses(tail(rest), xanRevAppend(tail(f), reqs), ens, decs);
      } else if (al_eq(head(f), sym("ensures"))) {
        return xanParseClauses(tail(rest), reqs, xanRevAppend(tail(f), ens), decs);
      } else if (al_eq(head(f), sym("decreases"))) {
        return xanParseClauses(tail(rest), reqs, ens, xanRevAppend(tail(f), decs));
      } else {
        return [reverse(reqs), reverse(ens), reverse(decs), rest];
      }
    } else {
      return [reverse(reqs), reverse(ens), reverse(decs), rest];
    }
  }
}

/**
 * Explicit-stack mirror of the compiler's xa-ret-mentions-result-loop: does an unquoted `result` symbol occur
 * anywhere in a form, call heads included (quote and __xa_vec_lit subforms skipped)?
 */
function xanCcRetMentionsResultLoop(stk) {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (symbolp(e)) {
      if (al_equal(stringDowncase(String(e)), "result")) {
        return true;
      } else {
        return xanCcRetMentionsResultLoop(rem);
      }
    } else if (pairp(e)) {
      const hd = head(e);
      if ((symbolp(hd) &&
        (al_equal(stringDowncase(String(hd)), "quote") || al_equal(String(hd), "__xa_vec_lit")))) {
        return xanCcRetMentionsResultLoop(rem);
      } else {
        return xanCcRetMentionsResultLoop(cons(head(e), cons(tail(e), rem)));
      }
    } else {
      return xanCcRetMentionsResultLoop(rem);
    }
  }
}

/** Mirror of the compiler's xa-ret-pred-head-p (second return-spec item starts with a refinement predicate). */
function xanCcRetPredHeadP(p0) {
  return (
    pairp(p0)
      ? (
        symbolp(head(p0))
          ? (() => {
            const s = stringDowncase(String(head(p0)));
            return (
              al_equal(s, "=") ||
              (
                al_equal(s, "<") ||
                (
                  al_equal(s, ">") ||
                  (
                    al_equal(s, "<=") ||
                    (
                      al_equal(s, ">=") ||
                      (
                        al_equal(s, "fx=") ||
                        (
                          al_equal(s, "fx<") ||
                          (
                            al_equal(s, "fx>") ||
                            (
                              al_equal(s, "fx<=") ||
                              (
                                al_equal(s, "fx>=") ||
                                (
                                  al_equal(s, "f64=") ||
                                  (
                                    al_equal(s, "f64<") ||
                                    (
                                      al_equal(s, "f64>") ||
                                      (
                                        al_equal(s, "and") ||
                                        (
                                          al_equal(s, "or") ||
                                          (
                                            al_equal(s, "not") ||
                                            (
                                              al_equal(s, "eq") ||
                                              (
                                                al_equal(s, "equal") ||
                                                (
                                                  al_equal(s, "null") ||
                                                  (
                                                    al_equal(s, "pairp") ||
                                                    (
                                                      al_equal(s, "vecp") ||
                                                      (
                                                        al_equal(s, "pvecp") ||
                                                        (
                                                          al_equal(s, "mapp") ||
                                                          (al_equal(s, "numberp") || (al_equal(s, "stringp") || al_equal(s, "symbolp")))
                                                        )
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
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

/**
 * Decide exactly like the compiler's return splitter whether `(T0 P0)` is a refinement (type T0 plus runtime
 * ensures P0), so no contract the compiler emits is dropped (e.g. `(list (fail result))`, V-03).
 */
function xanCcRetSplitP(rawret, tmap, tpSet, epSet) {
  if ((!(pairp(rawret) && (xanProperListLen(rawret) === 2n) && pairp(head(tail(rawret)))))) {
    return null;
  } else {
    const t0 = head(rawret);
    const p0 = head(tail(rawret));
    const ment = ((!tpSet.has(sym("result"))) ? xanCcRetMentionsResultLoop([p0]) : null);
    if ((!symbolp(t0))) {
      return true;
    } else {
      const ts = stringDowncase(String(t0));
      if ((al_equal(ts, "values") ||
        al_equal(ts, "fn") ||
        al_equal(ts, "struct") ||
        al_equal(ts, "?") ||
        al_equal(ts, "or") ||
        al_equal(ts, "tuple"))) {
        return null;
      } else if (((!(tmap === null)) && tmap.has(t0))) {
        if ((xanTmapArity(tmap, t0) > 0n)) {
          return ment;
        } else {
          return true;
        }
      } else if ((al_equal(ts, "list") ||
        al_equal(ts, "vec") ||
        al_equal(ts, "pvec") ||
        al_equal(ts, "!vec") ||
        al_equal(ts, "future") ||
        al_equal(ts, "pid"))) {
        if (((!al_truthy(ment)) &&
          symbolp(head(p0)) &&
          al_equal(stringDowncase(String(head(p0))), "or") &&
          al_truthy(xanTypeExprP(p0, tmap, tpSet, epSet, null)))) {
          return null;
        } else {
          return (al_truthy(ment) ? ment : xanCcRetPredHeadP(p0));
        }
      } else {
        return true;
      }
    }
  }
}

/**
 * Build the implicit length invariant contributed by a length-indexed vector type, or nil when the type carries
 * no length or its element lanes are unmodelled floats (f32-vec/f64-vec stay fail-closed).
 */
function xanTylenFact(ty, subj) {
  if ((!(pairp(ty) && al_truthy(xanProperListP(ty)) && symbolp(head(ty))))) {
    return null;
  } else {
    const hd = head(ty);
    const bs = xanUnbangTypeStr(hd);
    const n = xanProperListLen(tail(ty));
    if ((al_equal(bs, "vec") && (n === 2n) && al_truthy(xanTylenLitP(nth(2n, ty))))) {
      return [sym("="), [sym("vec-len"), subj], nth(2n, ty)];
    } else if ((al_truthy(xanPackedVecBaseP(bs)) && (n === 1n) && al_truthy(xanTylenLitP(head(tail(ty)))))) {
      const op = xanTylenLenOp(bs);
      if ((op === null)) {
        return null;
      } else {
        return [sym("="), [op, subj], head(tail(ty))];
      }
    } else {
      return null;
    }
  }
}

/** Collect, in parameter order, the implicit length invariants a function's length-indexed parameter types assume. */
function xanTylenParamFacts(names, types, acc) {
  if (((names === null) || (types === null))) {
    return reverse(acc);
  } else {
    const f = xanTylenFact(head(types), head(names));
    return xanTylenParamFacts(tail(names), tail(types), ((f === null) ? acc : cons(f, acc)));
  }
}

/** Build the proof obligation a length-indexed return type adds, so the length is checked rather than assumed. */
function xanTylenRetEns(ty) {
  const f = xanTylenFact(ty, sym("result"));
  if ((f === null)) {
    return null;
  } else {
    return [f];
  }
}

/**
 * Parse a plain or polymorphic def/defun/def-/defun-local form ->
 * (cons t (vec nm pnames ptypes ret-ty cap-mode cap-spec reqs ens decs body fn-tparams fn-eparams has-rest))
 */
function xanParseDefun(f, tmap, normAmap) {
  if ((xanProperListLen(f) < 4n)) {
    return cons(null, "Malformed def/defun form");
  } else {
    const hdr = xanParseDefHeader(head(tail(f)));
    const ps = nth(2n, f);
    if ((hdr === null)) {
      return cons(null, "Invalid function header");
    } else if (al_truthy(xanReservedOpP(head(hdr)))) {
      return cons(null, ("Cannot redefine builtin/special op '" + String(head(hdr)) + "'"));
    } else if ((!al_truthy(xanProperListP(ps)))) {
      return xanErrCat("Malformed parameter list in ", String(head(hdr)));
    } else {
      const nm = head(hdr);
      const rawPs = tail(hdr);
      return xanLetOk((sp(xanSplitDefParams(rawPs, ("function " + String(nm)))))(), (() => {
        const tps = head(sp);
        const eps = tail(sp);
        const tpSet = xanModBindSyms(tps, new Map());
        const epSet = xanModBindSyms(eps, new Map());
        return xanLetOk((pv(xanParseParams(ps, tmap, normAmap, tpSet, epSet, String(nm), new Map(), null, null, null, null)))(), (() => {
          const pnames = al_at(pv, 0n);
          const ptypes = al_at(pv, 1n);
          const ireqs = al_at(pv, 3n);
          const hasRest = al_at(pv, 4n);
          const rest0 = tail(tail(tail(f)));
          const hasRet = (pairp(rest0) ? (al_truthy(xanArrowSymP(head(rest0))) ? pairp(tail(rest0)) : null) : null);
          const retSpec = (al_truthy(hasRet) ? head(tail(rest0)) : null);
          const retIsRef = (al_truthy(hasRet) ? xanCcRetSplitP(retSpec, tmap, tpSet, epSet) : null);
          const rawRetTy = (al_truthy(hasRet) ? (al_truthy(retIsRef) ? head(retSpec) : retSpec) : null);
          const iens = (al_truthy(retIsRef) ? [head(tail(retSpec))] : null);
          return xanLetOk((_amb(
            (
              (al_truthy(retIsRef) && al_truthy(xanTypeExprP(retSpec, tmap, tpSet, epSet, true)))
                ? cons(
                  null,
                  ("Ambiguous return spec in " + String(nm) + ": the compiler treats it as a refinement because it mentions `result`" + " (rename the `result`/`Result` type or alias)")
                )
                : cons(true, null)
            )
          ))(
            retTy(
              (
                al_truthy(hasRet)
                  ? xanResolveDefRetTypeExpr(rawRetTy, tmap, normAmap, tpSet, epSet, ("return type of " + String(nm)))
                  : cons(true, null)
              )
            )
          ), (() => {
            const rest1 = (al_truthy(hasRet) ? tail(tail(rest0)) : rest0);
            const hasCap = (pairp(rest1) ? (al_truthy(xanCapFormP(head(rest1))) ? pairp(tail(rest1)) : null) : null);
            const cinfo = (al_truthy(hasCap) ? xanParseFnCapSpec(head(rest1), epSet) : [sym("pure"), null, ""]);
            if ((!(al_at(cinfo, 1n) === null))) {
              return cons(null, al_at(cinfo, 1n));
            } else {
              const rest2 = (al_truthy(hasCap) ? tail(rest1) : rest1);
              const pureP = al_eq(al_at(cinfo, 0n), sym("pure"));
              const lreqs = (al_truthy(pureP) ? xanTylenParamFacts(pnames, ptypes, null) : null);
              const lens = (al_truthy(pureP) ? xanTylenRetEns(retTy) : null);
              const clv = xanParseClauses(rest2, reverse(xanAppendFast(lreqs, ireqs)), reverse(xanAppendFast(iens, lens)), null);
              const reqs = al_at(clv, 0n);
              const ens = al_at(clv, 1n);
              const decs = al_at(clv, 2n);
              const body = al_at(clv, 3n);
              if ((body === null)) {
                return cons(null, ("Empty function body in " + String(nm)));
              } else {
                return xanLetOk((reqs1(xanNormLetList(reqs, tmap, normAmap, tpSet, epSet, String(nm), null)))(
                  ens1(xanNormLetList(ens, tmap, normAmap, tpSet, epSet, String(nm), null)),
                  decs1(xanNormLetList(decs, tmap, normAmap, tpSet, epSet, String(nm), null)),
                  body1(xanNormLetList(body, tmap, normAmap, tpSet, epSet, String(nm), null))
                ), cons(
                  true,
                  [
                    nm,
                    pnames,
                    ptypes,
                    retTy,
                    al_at(cinfo, 0n),
                    al_at(cinfo, 2n),
                    reqs1,
                    ens1,
                    decs1,
                    body1,
                    tps,
                    eps,
                    hasRest
                  ]
                ));
              }
            }
          })());
        })());
      })());
    }
  }
}

/**
 * Collect all declarations: structs, datas, defuns, laws
 * Returns (cons t (vec smap snames dmap vmap defuns dmap-fns laws effects allowed))
 * Generate module-flattened constructor aliases (mod__make-S) when a struct name contains '__'.
 */
function xanStructMakeSymsLoop(nstr, i, n, acc) {
  if ((al_wrap((i + 1n)) >= n)) {
    return acc;
  } else if (((al_at(nstr, i) === 95n) && (al_at(nstr, al_wrap((i + 1n))) === 95n))) {
    const cand = stringToSymbol((al_sub(nstr, 0n, i) + "__make-" + al_sub(nstr, al_wrap((i + 2n)), n)));
    return xanStructMakeSymsLoop(nstr, al_wrap((i + 1n)), n, cons(cand, acc));
  } else {
    return xanStructMakeSymsLoop(nstr, al_wrap((i + 1n)), n, acc);
  }
}

/** Return all valid make-S constructor symbol spellings for a struct (plain and module-flattened). */
function xanStructMakeSyms(sn) {
  const nstr = stringDowncase(String(sn));
  const mk1 = stringToSymbol(("make-" + nstr));
  return cons(mk1, xanStructMakeSymsLoop(nstr, 0n, al_len(nstr), null));
}

/** Collect generated accessor (S-f) and functional updater (S-with-f) symbols for a struct's fields. */
function xanStructFieldOpSyms(nstr, fields, acc) {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    const fn = stringDowncase(String(head(head(fields))));
    return xanStructFieldOpSyms(nstr, tail(fields), cons(stringToSymbol((nstr + "-with-" + fn)), cons(stringToSymbol((nstr + "-" + fn)), acc)));
  }
}

/** Collect all auto-generated predicate, constructor, accessor, and updater symbols for a struct. */
function xanStructOpSyms(sn, fields) {
  const nstr = stringDowncase(String(sn));
  const mks = xanStructMakeSyms(sn);
  const pr = stringToSymbol((nstr + "-p"));
  return xanAppendFast(cons(pr, mks), xanStructFieldOpSyms(nstr, fields, null));
}

/** Collect generated field accessor (V-f) symbols for one ADT variant. */
function xanDataVarFieldOpSyms(vstr, fspecs, acc) {
  if ((fspecs === null)) {
    return reverse(acc);
  } else {
    const fn = stringDowncase(String(head(head(fspecs))));
    return xanDataVarFieldOpSyms(vstr, tail(fspecs), cons(stringToSymbol((vstr + "-" + fn)), acc));
  }
}

/** Collect constructor, predicate, and field-accessor symbols for all variants of an ADT. */
function xanDataVarOpSyms(vars, acc) {
  if ((vars === null)) {
    return acc;
  } else {
    const v = head(vars);
    const vn = head(v);
    const vstr = stringDowncase(String(vn));
    const fops = xanDataVarFieldOpSyms(vstr, tail(v), null);
    return xanDataVarOpSyms(tail(vars), xanAppendFast(acc, cons(vn, cons(stringToSymbol((vstr + "-p")), fops))));
  }
}

/** Collect all auto-generated predicate, constructor, and accessor symbols for a data declaration. */
function xanDataOpSyms(dname, vars) {
  return cons(stringToSymbol((stringDowncase(String(dname)) + "-p")), xanDataVarOpSyms(vars, null));
}

/** Reserve generated struct/ADT operator symbols, failing closed on builtin or user-definition collisions. */
function xanClaimOpSyms(ops, used, allowed, ctx) {
  if ((ops === null)) {
    return cons(true, cons(used, allowed));
  } else {
    const op = head(ops);
    if (al_truthy(xanReservedOpP(op))) {
      return cons(
        null,
        ("Name collision in " + ctx + ": generated op '" + String(op) + "' collides with reserved/builtin op")
      );
    } else if (used.has(op)) {
      return cons(
        null,
        ("Name collision in " + ctx + ": generated op '" + String(op) + "' collides with existing definition")
      );
    } else {
      return xanClaimOpSyms(tail(ops), mapPut(used, op, true), mapPut(allowed, op, true), ctx);
    }
  }
}

/** Collect and validate all top-level struct, data, type, defun, and law declarations and check struct acyclicity. */
function xanCollectDecls(forms, tmap, normAmap, smap, snames, dmap, vmap, defuns, fnmap, laws, effects, allowed, used) {
  if ((forms === null)) {
    return xanLetOk((cr(xanCheckAllStructCycles(reverse(snames), smap, new Map())))(), cons(
      true,
      [smap, reverse(snames), dmap, vmap, reverse(defuns), fnmap, reverse(laws), effects, allowed]
    ));
  } else {
    const f = head(forms);
    if (((!pairp(f)) || (!al_truthy(xanProperListP(f))) || (!symbolp(head(f))))) {
      return cons(null, "Unsupported non-list top-level form in verified program");
    } else {
      const hd = head(f);
      if ((al_eq(hd, sym("struct")) || al_eq(hd, sym("defstruct")))) {
        const hdr = xanParseTypeHeader(head(tail(f)));
        const sn = head(hdr);
        const tps = tail(hdr);
        const tchk = xanValidateTparams(tps, ("struct " + String(sn)));
        if ((smap.has(sn) || dmap.has(sn))) {
          return cons(null, ("Duplicate type definition '" + String(sn) + "'"));
        } else if ((head(tchk) === null)) {
          return tchk;
        } else {
          const tpSet = xanModBindSyms(tps, new Map());
          return xanLetOk((fr(xanParseFieldSpecs(tail(tail(f)), tmap, normAmap, tpSet, ("struct " + String(sn)), new Map(), null)))(cl(xanClaimOpSyms(xanStructOpSyms(sn, fr), used, allowed, ("struct " + String(sn))))), (() => {
            const srec = [tps, fr];
            return xanCollectDecls(tail(forms), tmap, normAmap, mapPut(smap, sn, srec), cons(sn, snames), dmap, vmap, defuns, fnmap, laws, effects, tail(cl), head(cl));
          })());
        }
      } else if (al_eq(hd, sym("data"))) {
        const hdr = xanParseTypeHeader(head(tail(f)));
        const dn = head(hdr);
        const tps = tail(hdr);
        const tchk = xanValidateTparams(tps, ("data " + String(dn)));
        if ((smap.has(dn) || dmap.has(dn))) {
          return cons(null, ("Duplicate type definition '" + String(dn) + "'"));
        } else if ((head(tchk) === null)) {
          return tchk;
        } else {
          const tpSet = xanModBindSyms(tps, new Map());
          return xanLetOk((vr(xanParseDataVariants(dn, tail(tail(f)), tmap, normAmap, tpSet, vmap, null)))(), (() => {
            const vlist = head(vr);
            const vmap1 = tail(vr);
            const drec = [tps, vlist];
            if ((vlist === null)) {
              return cons(null, ("Data type '" + String(dn) + "' must have at least one variant"));
            } else {
              return xanLetOk((cl(xanClaimOpSyms(xanDataOpSyms(dn, vlist), used, allowed, ("data " + String(dn)))))(), xanCollectDecls(tail(forms), tmap, normAmap, smap, snames, mapPut(dmap, dn, drec), vmap1, defuns, fnmap, laws, effects, tail(cl), head(cl)));
            }
          })());
        }
      } else if (al_eq(hd, sym("type"))) {
        return xanCollectDecls(tail(forms), tmap, normAmap, smap, snames, dmap, vmap, defuns, fnmap, laws, effects, allowed, used);
      } else if (al_truthy(xanDefHeadP(hd))) {
        return xanLetOk((d(xanParseDefun(f, tmap, normAmap)))(), (() => {
          const nm = al_at(d, 0n);
          const capMode = al_at(d, 4n);
          if ((fnmap.has(nm) || used.has(nm))) {
            return cons(
              null,
              ("Name collision: function '" + String(nm) + "' collides with existing function or struct/data op")
            );
          } else if ((al_eq(capMode, sym("effect")) &&
            ((!(al_at(d, 6n) === null)) || (!(al_at(d, 7n) === null)) || (!(al_at(d, 8n) === null))))) {
            return cons(
              null,
              ("Verification error in " + String(nm) + ": effectful function cannot have requires/ensures/decreases contracts")
            );
          } else {
            const eff1 = (al_eq(capMode, sym("effect")) ? mapPut(effects, nm, al_at(d, 5n)) : effects);
            const all1 = (al_eq(capMode, sym("pure")) ? mapPut(allowed, nm, true) : allowed);
            return xanCollectDecls(tail(forms), tmap, normAmap, smap, snames, dmap, vmap, cons(d, defuns), mapPut(fnmap, nm, d), laws, eff1, all1, mapPut(used, nm, true));
          }
        })());
      } else if ((al_eq(hd, sym("law")) || al_eq(hd, sym("bidi-law")) || al_eq(hd, sym("verify-theorem")))) {
        if ((!al_truthy(xanLawFormValidP(f)))) {
          return cons(null, "Malformed law/verify-theorem form");
        } else {
          const lctx = ("law " + String(head(tail(f))));
          return xanLetOk((vchk(xanCheckUniqueSyms(nth(2n, f), new Map(), lctx)))(
            nlhs(xanNormLetExpr(nth(3n, f), tmap, normAmap, new Map(), new Map(), lctx)),
            nrhs(xanNormLetExpr(nth(4n, f), tmap, normAmap, new Map(), new Map(), lctx))
          ), (() => {
            const nf = [head(f), head(tail(f)), nth(2n, f), nlhs, nrhs];
            return xanCollectDecls(tail(forms), tmap, normAmap, smap, snames, dmap, vmap, defuns, fnmap, cons(nf, laws), effects, allowed, used);
          })());
        }
      } else if ((al_eq(hd, sym("export")) || al_eq(hd, sym("export-c")))) {
        return xanCollectDecls(tail(forms), tmap, normAmap, smap, snames, dmap, vmap, defuns, fnmap, laws, effects, allowed, used);
      } else if (al_eq(hd, sym("extern-c"))) {
        const eff1 = ((pairp(tail(f)) && symbolp(head(tail(f)))) ? mapPut(effects, head(tail(f)), "!ffi") : effects);
        return xanCollectDecls(tail(forms), tmap, normAmap, smap, snames, dmap, vmap, defuns, fnmap, laws, eff1, allowed, used);
      } else {
        return cons(null, ("Unsupported top-level form (" + String(hd) + ") in verified program"));
      }
    }
  }
}

/**
 * Static Purity + Lexical Shadowing + Duplicate Binder + Match Exhaustiveness Auditor
 * Validate match pattern structure, arities, and (or ...) branch consistency while detecting duplicate binders.
 */
function xanPatCollectVars(pat, vmap, smap, seen, ctx) {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || stringp(pat))) {
    return cons(true, seen);
  } else if (symbolp(pat)) {
    if ((al_eq(pat, sym("_")) || (vmap.has(pat) && (al_at(vmap.get(pat), 2n) === null)))) {
      return cons(true, seen);
    } else if (seen.has(pat)) {
      return cons(null, ("Match error: duplicate pattern variable '" + String(pat) + "' in " + ctx));
    } else {
      return cons(true, mapPut(seen, pat, true));
    }
  } else if ((pairp(pat) && al_truthy(xanProperListP(pat)) && symbolp(head(pat)))) {
    const hd = head(pat);
    if ((al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")) || al_eq(hd, sym("__xan_float")))) {
      return cons(true, seen);
    } else if (al_eq(hd, sym("or"))) {
      if ((tail(pat) === null)) {
        return xanErrCat("Match error: empty (or) pattern in ", ctx);
      } else {
        return xanPatCheckOrAlts(tail(pat), vmap, smap, seen, ctx, null);
      }
    } else if (al_eq(hd, sym("cons"))) {
      if ((!(xanProperListLen(tail(pat)) === 2n))) {
        return xanErrCat("Match error: cons pattern expects 2 args in ", ctx);
      } else {
        return xanPatCollectVarsList(tail(pat), vmap, smap, seen, ctx);
      }
    } else if (vmap.has(hd)) {
      const nf = xanProperListLen(al_at(vmap.get(hd), 2n));
      if ((!(xanProperListLen(tail(pat)) === nf))) {
        return cons(
          null,
          ("Match error: variant '" + String(hd) + "' expects " + String(nf) + " fields in " + ctx)
        );
      } else {
        return xanPatCollectVarsList(tail(pat), vmap, smap, seen, ctx);
      }
    } else if (smap.has(hd)) {
      const nf = xanProperListLen(al_at(smap.get(hd), 1n));
      if ((!(xanProperListLen(tail(pat)) === nf))) {
        return cons(null, ("Match error: struct '" + String(hd) + "' expects " + String(nf) + " fields in " + ctx));
      } else {
        return xanPatCollectVarsList(tail(pat), vmap, smap, seen, ctx);
      }
    } else {
      return cons(null, ("Match error: unknown pattern constructor '" + String(hd) + "' in " + ctx));
    }
  } else {
    return xanErrCat("Match error: invalid pattern in ", ctx);
  }
}

/** Validate a sequence of nested match sub-patterns while accumulating bound variables. */
function xanPatCollectVarsList(ps, vmap, smap, seen, ctx) {
  if ((ps === null)) {
    return cons(true, seen);
  } else {
    return xanLetOk((r(xanPatCollectVars(head(ps), vmap, smap, seen, ctx)))(), xanPatCollectVarsList(tail(ps), vmap, smap, r, ctx));
  }
}

/** Check that every key in a list is present in a comparison map. */
/** @template K, V @param {readonly K[]} ks @param {ReadonlyMap<K, V>} m2 @returns {boolean} */
function xanMapSameKeysLoop(ks, m2) {
  return xanListAllP(((x) => {
    return al_bool(m2.has(x));
  }), ks);
}

/** Extract the list of variables bound by a match pattern (excluding wildcards, literals, and nullary ADTs). */
function xanPatVarList(pat, vmap, acc) {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || stringp(pat))) {
    return acc;
  } else if (symbolp(pat)) {
    if ((al_eq(pat, sym("_")) || (vmap.has(pat) && (al_at(vmap.get(pat), 2n) === null)))) {
      return acc;
    } else {
      return cons(pat, acc);
    }
  } else if ((pairp(pat) && al_truthy(xanProperListP(pat)) && symbolp(head(pat)))) {
    if ((al_eq(head(pat), sym("quote")) ||
      al_eq(head(pat), sym("__xa_vec_lit")) ||
      al_eq(head(pat), sym("__xan_float")))) {
      return acc;
    } else if (al_eq(head(pat), sym("or"))) {
      if (pairp(tail(pat))) {
        return xanPatVarList(head(tail(pat)), vmap, acc);
      } else {
        return acc;
      }
    } else {
      return xanPatVarListLoop(tail(pat), vmap, acc);
    }
  } else {
    return acc;
  }
}

/** Collect pattern-bound variables across a list of sub-patterns. */
function xanPatVarListLoop(ps, vmap, acc) {
  if ((ps === null)) {
    return acc;
  } else {
    return xanPatVarListLoop(tail(ps), vmap, xanPatVarList(head(ps), vmap, acc));
  }
}

/** Verify that every branch of an (or ...) pattern binds the exact same set of pattern variables. */
function xanPatCheckOrAlts(alts, vmap, smap, outerSeen, ctx, refInfo) {
  if ((alts === null)) {
    return cons(true, ((refInfo === null) ? outerSeen : tail(refInfo)));
  } else {
    return xanLetOk((r(xanPatCollectVars(head(alts), vmap, smap, outerSeen, ctx)))(), (() => {
      const altVars = xanPatVarList(head(alts), vmap, null);
      const altMap = r;
      if ((refInfo === null)) {
        return xanPatCheckOrAlts(tail(alts), vmap, smap, outerSeen, ctx, cons(altVars, altMap));
      } else {
        const refVars = head(refInfo);
        const refMap = tail(refInfo);
        if ((al_truthy(xanMapSameKeysLoop(refVars, altMap)) &&
          al_truthy(xanMapSameKeysLoop(altVars, refMap)))) {
          return xanPatCheckOrAlts(tail(alts), vmap, smap, outerSeen, ctx, refInfo);
        } else {
          return cons(null, ("Match error: (or ...) alternatives bind different variables in " + ctx));
        }
      }
    })());
  }
}

/** Return true if a match pattern always succeeds (wildcard or a variable that is not a nullary ADT constructor). */
function xanPatIrrefutableP(pat, vmap) {
  if (al_eq(pat, sym("_"))) {
    return true;
  } else if ((symbolp(pat) && (!(pat === null)) && (!(al_eq(pat, true))))) {
    return al_bool((!(vmap.has(pat) && (al_at(vmap.get(pat), 2n) === null))));
  } else {
    return null;
  }
}

/** Return the owning ADT name if a pattern matches a declared ADT constructor, else nil. */
function xanPatAdtType(pat, vmap) {
  if ((symbolp(pat) && vmap.has(pat) && (al_at(vmap.get(pat), 2n) === null))) {
    return al_at(vmap.get(pat), 0n);
  } else if ((pairp(pat) && al_truthy(xanProperListP(pat)) && symbolp(head(pat)) && vmap.has(head(pat)))) {
    return al_at(vmap.get(head(pat)), 0n);
  } else {
    return null;
  }
}

/** Return the constructor name if a pattern unconditionally covers that variant (nullary or all-irrefutable subpats). */
function xanPatTopCtorCovered(pat, vmap) {
  if ((symbolp(pat) && vmap.has(pat) && (al_at(vmap.get(pat), 2n) === null))) {
    return pat;
  } else if ((pairp(pat) && al_truthy(xanProperListP(pat)) && symbolp(head(pat)) && vmap.has(head(pat)))) {
    if (al_truthy(xanAllIrrefPatsP(tail(pat), vmap))) {
      return head(pat);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Check that every sub-pattern in a constructor pattern is irrefutable. */
function xanAllIrrefPatsP(ps, vmap) {
  if ((ps === null)) {
    return true;
  } else {
    return (al_truthy(xanPatIrrefutableP(head(ps), vmap)) ? xanAllIrrefPatsP(tail(ps), vmap) : null);
  }
}

/** Distribute nested `(or ...)` patterns inside constructor arguments into a list of flat patterns (bounded by cap). */
function xanDistPatOr(pat, cap) {
  if ((cap <= 0n)) {
    return [pat];
  } else if ((pairp(pat) && al_truthy(xanProperListP(pat)) && al_eq(head(pat), sym("or")))) {
    return xanDistPatOrAlts(tail(pat), cap, null);
  } else if ((pairp(pat) &&
    al_truthy(xanProperListP(pat)) &&
    symbolp(head(pat)) &&
    (!(al_eq(head(pat), sym("quote")))))) {
    const argLists = xanDistPatArgs(tail(pat), cap);
    return xanWrapCtorArgLists(head(pat), argLists, null);
  } else {
    return [pat];
  }
}

/** Flatten alternatives of an `(or ...)` pattern for nested exhaustiveness distribution. */
function xanDistPatOrAlts(alts, cap, acc) {
  if (((alts === null) || (cap <= 0n))) {
    return reverse(acc);
  } else {
    const xs = xanDistPatOr(head(alts), cap);
    const n = xanProperListLen(xs);
    return xanDistPatOrAlts(tail(alts), al_wrap((cap - n)), xanRevAppend(xs, acc));
  }
}

/** Cartesian-expand constructor argument lists that may contain nested `(or ...)` patterns, bounded by cap. */
function xanDistPatArgs(args, cap) {
  if ((args === null)) {
    return [null];
  } else {
    const heads = xanDistPatOr(head(args), cap);
    const tails = xanDistPatArgs(tail(args), cap);
    return xanCartConsPats(heads, tails, cap, null);
  }
}

/** Prepend each head pattern onto every tail pattern list up to cap total combinations. */
function xanCartConsPats(heads, tails, cap, acc) {
  if (((heads === null) || (cap <= 0n))) {
    return reverse(acc);
  } else {
    const row = xanConsEachTail(head(heads), tails, cap, null);
    const n = xanProperListLen(row);
    return xanCartConsPats(tail(heads), tails, al_wrap((cap - n)), xanRevAppend(row, acc));
  }
}

/** Prepend one head pattern onto each tail list up to cap entries. */
function xanConsEachTail(h, tails, cap, acc) {
  if (((tails === null) || (cap <= 0n))) {
    return reverse(acc);
  } else {
    return xanConsEachTail(h, tail(tails), al_wrap((cap - 1n)), cons(cons(h, head(tails)), acc));
  }
}

/** Wrap each expanded constructor argument list back with its constructor head symbol. */
function xanWrapCtorArgLists(hd, argLists, acc) {
  if ((argLists === null)) {
    return reverse(acc);
  } else {
    return xanWrapCtorArgLists(hd, tail(argLists), cons(cons(hd, head(argLists)), acc));
  }
}

/** Push each distributed pattern as a coverage item into acc. */
function xanPushOrItems(pats, hasg, fromOr, acc) {
  if ((pats === null)) {
    return acc;
  } else {
    return xanPushOrItems(tail(pats), hasg, fromOr, cons([head(pats), hasg, fromOr], acc));
  }
}

/** Flatten top-level and nested (or ...) match patterns into individual (pat has-guard from-or) coverage items. */
function xanExpandOrItems(pat, hasg, fromOr, acc) {
  if ((pairp(pat) && al_truthy(xanProperListP(pat)) && al_eq(head(pat), sym("or")))) {
    return xanExpandOrAlts(tail(pat), hasg, acc);
  } else {
    const dpats = xanDistPatOr(pat, 64n);
    return xanPushOrItems(dpats, hasg, (al_truthy(fromOr) ? fromOr : al_bool((!(tail(dpats) === null)))), acc);
  }
}

/** Flatten each alternative of an (or ...) pattern into the coverage item list. */
function xanExpandOrAlts(alts, hasg, acc) {
  if ((alts === null)) {
    return acc;
  } else {
    return xanExpandOrAlts(tail(alts), hasg, xanExpandOrItems(head(alts), hasg, true, acc));
  }
}

/** Expand all clauses of a match expression into a flat list of coverage items for exhaustiveness checking. */
function xanExpandMatchClauses(cls, acc) {
  if ((cls === null)) {
    return cons(true, reverse(acc));
  } else {
    const sr = xanSplitMatchClause(head(cls));
    if ((al_at(sr, 0n) === null)) {
      return cons(null, "Match error: malformed match clause");
    } else {
      return xanExpandMatchClauses(tail(cls), xanExpandOrItems(al_at(sr, 1n), al_at(sr, 2n), null, acc));
    }
  }
}

/** Return true if every variant of an ADT is present in the covered-variant map. */
function xanAllVariantsCovP(vlist, covMap) {
  if ((vlist === null)) {
    return true;
  } else if (covMap.has(head(head(vlist)))) {
    return xanAllVariantsCovP(tail(vlist), covMap);
  } else {
    return null;
  }
}

/** Return true if any pattern item in a match expression references an ADT constructor. */
function xanItemsHasAdtP(items, vmap) {
  if ((items === null)) {
    return null;
  } else if ((!(xanPatAdtType(al_at(head(items), 0n), vmap) === null))) {
    return true;
  } else {
    return xanItemsHasAdtP(tail(items), vmap);
  }
}

/** Classify a literal match pattern as 'bool_true (t/'t), 'bool_false (nil/'nil), or nil. */
function xanPatBoolLit(pat) {
  if (al_eq(pat, true)) {
    return sym("bool_true");
  } else if ((pat === null)) {
    return sym("bool_false");
  } else if ((pairp(pat) && (xanProperListLen(pat) === 2n) && al_eq(head(pat), sym("quote")))) {
    if (al_eq(head(tail(pat)), true)) {
      return sym("bool_true");
    } else if ((head(tail(pat)) === null)) {
      return sym("bool_false");
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Recursive nested-ADT exhaustiveness checker over unguarded pattern matrix
 * Filter expanded match coverage items down to unguarded patterns for nested-ADT exhaustiveness analysis.
 */
function xanUnguardedPats(items, acc) {
  if ((items === null)) {
    return reverse(acc);
  } else {
    const it = head(items);
    if (al_truthy(al_at(it, 1n))) {
      return xanUnguardedPats(tail(items), acc);
    } else {
      return xanUnguardedPats(tail(items), cons(al_at(it, 0n), acc));
    }
  }
}

/** Recursively verify whether a column of unguarded patterns exhausts an ADT (up to nesting depth 12). */
function xanPatListExhaustiveP(pats, dmap, vmap, depth) {
  if (((depth > 12n) || (pats === null))) {
    return null;
  } else if (al_truthy(xanAnyIrrefInPatsP(pats, vmap, al_bool((depth === 0n))))) {
    return true;
  } else {
    const dname = xanFirstAdtInPats(pats, vmap);
    if (((dname === null) || (!dmap.has(dname)))) {
      return null;
    } else {
      return xanAllVariantsNestedCovP(al_at(dmap.get(dname), 1n), pats, dmap, vmap, depth);
    }
  }
}

/** Return true if any pattern in a column is irrefutable (or top-level t wildcard). */
function xanAnyIrrefInPatsP(pats, vmap, allowTWild) {
  if ((pats === null)) {
    return null;
  } else {
    const p = head(pats);
    if ((al_truthy(xanPatIrrefutableP(p, vmap)) || (al_truthy(allowTWild) && al_eq(p, true)))) {
      return true;
    } else {
      return xanAnyIrrefInPatsP(tail(pats), vmap, allowTWild);
    }
  }
}

/** Find the first ADT type referenced in a pattern column to split nested exhaustiveness by constructor. */
function xanFirstAdtInPats(pats, vmap) {
  if ((pats === null)) {
    return null;
  } else {
    const a = xanPatAdtType(head(pats), vmap);
    if ((!(a === null))) {
      return a;
    } else {
      return xanFirstAdtInPats(tail(pats), vmap);
    }
  }
}

/** Specialize a pattern column to the sub-pattern rows matching one ADT variant constructor. */
function xanCollectCtorSubpats(vn, nf, pats, acc) {
  if ((pats === null)) {
    return reverse(acc);
  } else {
    const p = head(pats);
    if (((nf === 0n) && al_eq(p, vn))) {
      return xanCollectCtorSubpats(vn, nf, tail(pats), cons(null, acc));
    } else if ((pairp(p) && al_eq(head(p), vn) && (xanProperListLen(tail(p)) === nf))) {
      return xanCollectCtorSubpats(vn, nf, tail(pats), cons(tail(p), acc));
    } else {
      return xanCollectCtorSubpats(vn, nf, tail(pats), acc);
    }
  }
}

/** Specialize a multi-column pattern matrix on column-0 ADT constructor `vn` (arity `nf`). */
function xanSpecRowsCtor(vn, nf, rows, vmap, acc) {
  if ((rows === null)) {
    return reverse(acc);
  } else {
    const row = head(rows);
    const p0 = head(row);
    const rest = tail(row);
    if (((nf === 0n) && al_eq(p0, vn))) {
      return xanSpecRowsCtor(vn, nf, tail(rows), vmap, cons(rest, acc));
    } else if ((pairp(p0) && al_eq(head(p0), vn) && (xanProperListLen(tail(p0)) === nf))) {
      return xanSpecRowsCtor(vn, nf, tail(rows), vmap, cons(xanAppendFast(tail(p0), rest), acc));
    } else if (al_truthy(xanPatIrrefutableP(p0, vmap))) {
      return xanSpecRowsCtor(vn, nf, tail(rows), vmap, cons(xanAppendFast(xanRepeatKind(nf, sym("_"), null), rest), acc));
    } else {
      return xanSpecRowsCtor(vn, nf, tail(rows), vmap, acc);
    }
  }
}

/** Keep only matrix rows whose column-0 pattern is irrefutable, dropping column 0. */
function xanFilterIrrefCol0(rows, vmap, acc) {
  if ((rows === null)) {
    return reverse(acc);
  } else {
    const row = head(rows);
    if (al_truthy(xanPatIrrefutableP(head(row), vmap))) {
      return xanFilterIrrefCol0(tail(rows), vmap, cons(tail(row), acc));
    } else {
      return xanFilterIrrefCol0(tail(rows), vmap, acc);
    }
  }
}

/** Verify that every variant of an ADT has an exhaustive specialized sub-pattern matrix. */
function xanAllVariantsRowsCovP(vlist, rows, dmap, vmap, depth) {
  if ((vlist === null)) {
    return true;
  } else {
    const v = head(vlist);
    const vn = head(v);
    const nf = xanProperListLen(tail(v));
    const srows = xanSpecRowsCtor(vn, nf, rows, vmap, null);
    if (al_truthy(xanSubpatRowsExhaustiveP(srows, dmap, vmap, al_wrap((depth + 1n))))) {
      return xanAllVariantsRowsCovP(tail(vlist), rows, dmap, vmap, depth);
    } else {
      return null;
    }
  }
}

/** Check whether specialized sub-pattern rows for one ADT constructor are exhaustive (supports multi-column nested ADTs). */
function xanSubpatRowsExhaustiveP(rows, dmap, vmap, depth) {
  if (((depth > 12n) || (rows === null))) {
    return null;
  } else if ((head(rows) === null)) {
    return true;
  } else if ((tail(head(rows)) === null)) {
    return xanPatListExhaustiveP(xanMapCar(rows, null), dmap, vmap, al_wrap((depth + 1n)));
  } else if (al_truthy(xanAnyAllIrrefRowP(rows, vmap))) {
    return true;
  } else {
    const col0 = xanMapCar(rows, null);
    const dname = xanFirstAdtInPats(col0, vmap);
    if (((!(dname === null)) && dmap.has(dname))) {
      return xanAllVariantsRowsCovP(al_at(dmap.get(dname), 1n), rows, dmap, vmap, depth);
    } else {
      return xanSubpatRowsExhaustiveP(xanFilterIrrefCol0(rows, vmap, null), dmap, vmap, al_wrap((depth + 1n)));
    }
  }
}

/** Extract the first element from each sub-pattern row for single-field nested ADT recursion. */
function xanMapCar(xs, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xanMapCar(tail(xs), cons(head(head(xs)), acc));
  }
}

/** Check whether at least one multi-field constructor row has exclusively irrefutable field patterns. */
function xanAnyAllIrrefRowP(rows, vmap) {
  if ((rows === null)) {
    return null;
  } else if (al_truthy(xanAllIrrefPatsP(head(rows), vmap))) {
    return true;
  } else {
    return xanAnyAllIrrefRowP(tail(rows), vmap);
  }
}

/** Verify that every variant of an ADT has exhaustive specialized sub-pattern rows. */
function xanAllVariantsNestedCovP(vlist, pats, dmap, vmap, depth) {
  if ((vlist === null)) {
    return true;
  } else {
    const v = head(vlist);
    const vn = head(v);
    const nf = xanProperListLen(tail(v));
    const rows = xanCollectCtorSubpats(vn, nf, pats, null);
    if (al_truthy(xanSubpatRowsExhaustiveP(rows, dmap, vmap, depth))) {
      return xanAllVariantsNestedCovP(tail(vlist), pats, dmap, vmap, depth);
    } else {
      return null;
    }
  }
}

/** Entrypoint for static match exhaustiveness auditing over ADT, Bool, and guarded match arms. */
function xanCheckMatchExhaust(items, hasAdt, covWild, ungBt, ungBf, sawGuard, prevCov, adtTy, mixedAdt, ungAdts, onlyBool, dmap, vmap, ctx) {
  return xanCheckMatchExhaustLoop(items, items, hasAdt, covWild, ungBt, ungBf, sawGuard, prevCov, adtTy, mixedAdt, ungAdts, onlyBool, dmap, vmap, ctx);
}

/** Walk expanded match items enforcing guard fallbacks, forbidding t in (or ...), and checking ADT/Bool coverage. */
function xanCheckMatchExhaustLoop(allItems, items, hasAdt, covWild, ungBt, ungBf, sawGuard, prevCov, adtTy, mixedAdt, ungAdts, onlyBool, dmap, vmap, ctx) {
  if ((items === null)) {
    const adtCov = (
      (!(adtTy === null))
        ? (
          (!al_truthy(mixedAdt))
            ? (
              dmap.has(adtTy)
                ? al_or(
                  xanAllVariantsCovP(al_at(dmap.get(adtTy), 1n), ungAdts),
                  () => xanPatListExhaustiveP(xanUnguardedPats(allItems, null), dmap, vmap, 0n)
                )
                : null
            )
            : null
        )
        : null
    );
    const boolCov = (al_truthy(onlyBool) ? (al_truthy(ungBt) ? ungBf : null) : null);
    if ((al_truthy(sawGuard) && (!al_truthy(covWild)) && (!al_truthy(adtCov)) && (!al_truthy(boolCov)))) {
      return cons(
        null,
        ("Match error in " + ctx + ": non-exhaustive match (guarded arm requires unguarded fallback)")
      );
    } else if ((al_truthy(hasAdt) && (!al_truthy(covWild)) && (!al_truthy(adtCov)))) {
      return cons(null, ("Match error in " + ctx + ": non-exhaustive ADT match"));
    } else if ((al_truthy(onlyBool) &&
      (al_truthy(ungBt) || al_truthy(ungBf)) &&
      (!al_truthy(covWild)) &&
      (!al_truthy(boolCov)))) {
      return cons(null, ("Match error in " + ctx + ": non-exhaustive Bool match"));
    } else {
      return cons(true, null);
    }
  } else {
    const it = head(items);
    const pat = al_at(it, 0n);
    const hasg = al_at(it, 1n);
    const fromOr = al_at(it, 2n);
    const isOrTe = (al_truthy(fromOr) ? al_eq(pat, true) : null);
    if ((al_truthy(hasAdt) && al_truthy(isOrTe))) {
      return cons(null, ("Match error in " + ctx + ": t inside (or ...) is not an ADT wildcard"));
    } else {
      const isLast = al_bool((tail(items) === null));
      const irref = (al_truthy(isOrTe) ? null : xanPatIrrefutableP(pat, vmap));
      const atp = xanPatAdtType(pat, vmap);
      const nadt = ((adtTy === null) ? atp : adtTy);
      const nmixed = (
        al_truthy(mixedAdt)
          ? mixedAdt
          : (
            al_bool((!(adtTy === null))) &&
            (al_bool((!(atp === null))) && al_bool((!(al_eq(adtTy, atp)))))
          )
      );
      const adtDone = (
        (!(nadt === null))
          ? (
            (!al_truthy(nmixed))
              ? (dmap.has(nadt) ? xanAllVariantsCovP(al_at(dmap.get(nadt), 1n), ungAdts) : null)
              : null
          )
          : null
      );
      const nowPrev = (
        al_truthy(prevCov)
          ? prevCov
          : (
            al_truthy(covWild)
              ? covWild
              : (
                al_truthy(adtDone)
                  ? adtDone
                  : (al_truthy(onlyBool) ? (al_truthy(ungBt) ? ungBf : null) : null)
              )
          )
      );
      if (al_truthy(hasg)) {
        if ((al_truthy(isLast) && (!al_truthy(nowPrev)))) {
          return cons(
            null,
            ("Match error in " + ctx + ": non-exhaustive match (guarded arm requires unguarded fallback)")
          );
        } else {
          const nb = (
            al_truthy(onlyBool)
              ? (al_truthy(irref) ? irref : al_bool((!(xanPatBoolLit(pat) === null))))
              : null
          );
          return xanCheckMatchExhaustLoop(allItems, tail(items), hasAdt, covWild, ungBt, ungBf, true, nowPrev, nadt, nmixed, ungAdts, nb, dmap, vmap, ctx);
        }
      } else {
        const isWc = (
          al_truthy(irref)
            ? irref
            : (al_truthy(hasAdt) ? (al_bool((!al_truthy(fromOr))) && al_eq(pat, true)) : null)
        );
        const bl = xanPatBoolLit(pat);
        const nbt = (al_truthy(ungBt) ? ungBt : al_eq(bl, sym("bool_true")));
        const nbf = (al_truthy(ungBf) ? ungBf : al_eq(bl, sym("bool_false")));
        const cv = xanPatTopCtorCovered(pat, vmap);
        const nuadts = ((cv === null) ? ungAdts : mapPut(ungAdts, cv, true));
        const nb = (al_truthy(onlyBool) ? (al_truthy(isWc) ? isWc : al_bool((!(bl === null)))) : null);
        return xanCheckMatchExhaustLoop(allItems, tail(items), hasAdt, (al_truthy(covWild) ? covWild : isWc), nbt, nbf, sawGuard, nowPrev, nadt, nmixed, nuadts, nb, dmap, vmap, ctx);
      }
    }
  }
}

/**
 * Pure expression auditor: purity, value leaks, binder uniqueness, typed bind/lambda validation, builtin shadow, match exhaustiveness
 * Validate typed binder/lambda parameter specs against tmap/norm-amap/tp-set/ep-set, rejecting unique '!' types (even via aliases).
 */
function xanAuditTypedSpecs(pspecs, tctx, role, ctx) {
  if ((pspecs === null)) {
    return cons(true, null);
  } else {
    const sp = head(pspecs);
    if ((!(al_truthy(al_at(sp, 1n))))) {
      return xanAuditTypedSpecs(tail(pspecs), tctx, role, ctx);
    } else {
      return xanLetOk((exp(xanResolveTypeExpr(al_at(sp, 2n), al_at(tctx, 0n), al_at(tctx, 1n), al_at(tctx, 2n), al_at(tctx, 3n), (role + " '" + String(al_at(sp, 0n)) + "' in " + ctx))))(), (
        al_truthy(xanTypeIsUniqueP(exp))
          ? cons(
            null,
            ("Unique '!' type is forbidden in " + role + " '" + String(al_at(sp, 0n)) + "' in " + ctx + ": " + String(exp))
          )
          : xanAuditTypedSpecs(tail(pspecs), tctx, role, ctx)
      ));
    }
  }
}

/** Validate a typed &rest lambda parameter spec against tctx, enforcing list / (list T) shape and non-unique elements. */
function xanAuditRestSpec(hasRest, rsp, tctx, ctx) {
  if (((!al_truthy(hasRest)) || (rsp === null) || (!(al_truthy(al_at(rsp, 1n)))))) {
    return cons(true, null);
  } else {
    return xanLetOk((exp(xanResolveTypeExpr(al_at(rsp, 2n), al_at(tctx, 0n), al_at(tctx, 1n), al_at(tctx, 2n), al_at(tctx, 3n), ("&rest lambda parameter '" + String(al_at(rsp, 0n)) + "' in " + ctx))))(), (al_truthy(xanTypeIsUniqueP(exp)) ? cons(
      null,
      ("Unique '!' type is forbidden in &rest lambda parameter '" + String(al_at(rsp, 0n)) + "' in " + ctx + ": " + String(exp))
    ) : ((!al_truthy(xanRestTypeValidP(exp))) ? cons(
      null,
      ("Invalid &rest lambda parameter type for '" + String(al_at(rsp, 0n)) + "' in " + ctx + ": expected list or (list T), got " + String(exp))
    ) : cons(true, null))));
  }
}

/** Validate embedded typed bind/mv-let, let annotations, and lambda annotations inside let/let* /par-let bindings of effectful bodies. */
function xanAuditEffLetBinds(binds, bnd, seqP, tctx, ctx) {
  if ((!pairp(binds))) {
    return cons(true, bnd);
  } else {
    const b = head(binds);
    const lp = ((pairp(b) && (xanProperListLen(b) === 2n)) ? xanLetLhsParts(head(b)) : null);
    if ((!(lp === null))) {
      const nm = head(lp);
      return xanLetOk((_t(
        (
          (tail(lp) === null)
            ? cons(true, null)
            : xanResolveTypeExpr(tail(lp), al_at(tctx, 0n), al_at(tctx, 1n), al_at(tctx, 2n), al_at(tctx, 3n), ("let binder '" + String(nm) + "' in " + ctx))
        )
      ))(_r(xanAuditEffExpr(head(tail(b)), bnd, tctx, ctx))), (() => {
        const nbnd = mapPut(bnd, nm, true);
        if (al_truthy(seqP)) {
          return xanAuditEffLetBinds(tail(binds), nbnd, true, tctx, ctx);
        } else {
          return xanLetOk((rr(xanAuditEffLetBinds(tail(binds), bnd, null, tctx, ctx)))(), cons(true, mapPut(rr, nm, true)));
        }
      })());
    } else {
      return xanAuditEffLetBinds(tail(binds), bnd, seqP, tctx, ctx);
    }
  }
}

/** Validate embedded typed bind/mv-let and lambda annotations across match clauses of effectful bodies. */
function xanAuditEffMatch(cls, bnd, tctx, ctx) {
  if ((!pairp(cls))) {
    return cons(true, null);
  } else {
    const sr = xanSplitMatchClause(head(cls));
    if ((al_at(sr, 0n) === null)) {
      return xanAuditEffMatch(tail(cls), bnd, tctx, ctx);
    } else {
      const abnd = xanThreadPatBind(al_at(sr, 1n), bnd);
      return xanLetOk((_gr((al_truthy(al_at(sr, 2n)) ? xanAuditEffExpr(al_at(sr, 3n), abnd, tctx, ctx) : cons(true, null))))(_br(xanAuditEffExprList(al_at(sr, 4n), abnd, tctx, ctx))), xanAuditEffMatch(tail(cls), bnd, tctx, ctx));
    }
  }
}

/** Validate embedded typed bind/mv-let and lambda annotations across case branch bodies of effectful functions. */
function xanAuditEffCase(cls, bnd, tctx, ctx) {
  if ((!pairp(cls))) {
    return cons(true, null);
  } else {
    const cl = head(cls);
    if ((pairp(cl) && al_truthy(xanProperListP(cl)) && pairp(tail(cl)))) {
      return xanLetOk((_r(xanAuditEffExprList(tail(cl), bnd, tctx, ctx)))(), xanAuditEffCase(tail(cls), bnd, tctx, ctx));
    } else {
      return xanAuditEffCase(tail(cls), bnd, tctx, ctx);
    }
  }
}

/** Validate embedded typed bind/mv-let and lambda annotations across cond clauses of effectful functions. */
function xanAuditEffCond(cls, bnd, tctx, ctx) {
  if ((!pairp(cls))) {
    return cons(true, null);
  } else {
    const cl = head(cls);
    if ((pairp(cl) && al_truthy(xanProperListP(cl)))) {
      return xanLetOk((_r(xanAuditEffExprList(cl, bnd, tctx, ctx)))(), xanAuditEffCond(tail(cls), bnd, tctx, ctx));
    } else {
      return xanAuditEffCond(tail(cls), bnd, tctx, ctx);
    }
  }
}

/** Validate type annotations inside bind/mv-let and lambda forms within effectful function bodies without restricting effects. */
function xanAuditEffExprList(xs, bnd, tctx, ctx) {
  if ((xs === null)) {
    return cons(true, null);
  } else {
    return xanLetOk((_r(xanAuditEffExpr(head(xs), bnd, tctx, ctx)))(), xanAuditEffExprList(tail(xs), bnd, tctx, ctx));
  }
}

/** Walk an effectful expression solely to validate embedded typed bind/mv-let and lambda annotations. */
function xanAuditEffExpr(expr, bnd, tctx, ctx) {
  if (((!pairp(expr)) || (!al_truthy(xanProperListP(expr))))) {
    return cons(true, null);
  } else {
    const hd = head(expr);
    if ((!symbolp(hd))) {
      return xanAuditEffExprList(expr, bnd, tctx, ctx);
    } else if ((al_eq(hd, sym("quote")) ||
      al_eq(hd, sym("__xa_vec_lit")) ||
      al_eq(hd, sym("__xan_float")) ||
      bnd.has(hd))) {
      if (bnd.has(hd)) {
        return xanAuditEffExprList(tail(expr), bnd, tctx, ctx);
      } else {
        return cons(true, null);
      }
    } else if (((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) &&
      (xanProperListLen(expr) >= 3n))) {
      return xanLetOk((nbnd(xanAuditEffLetBinds(head(tail(expr)), bnd, al_eq(hd, sym("let*")), tctx, ctx)))(), xanAuditEffExprList(tail(tail(expr)), nbnd, tctx, ctx));
    } else if (al_eq(hd, sym("cond"))) {
      return xanAuditEffCond(tail(expr), bnd, tctx, ctx);
    } else if ((al_eq(hd, sym("case")) && (xanProperListLen(expr) >= 2n))) {
      return xanLetOk((_dk(xanCaseValidateClauses(tail(tail(expr)), null, null)))(_sr(xanAuditEffExpr(head(tail(expr)), bnd, tctx, ctx))), xanAuditEffCase(tail(tail(expr)), bnd, tctx, ctx));
    } else if ((al_eq(hd, sym("match")) && (xanProperListLen(expr) >= 2n))) {
      return xanLetOk((_sr(xanAuditEffExpr(head(tail(expr)), bnd, tctx, ctx)))(), xanAuditEffMatch(tail(tail(expr)), bnd, tctx, ctx));
    } else if ((al_eq(hd, sym("bind")) || al_eq(hd, sym("mv-let")))) {
      if ((xanProperListLen(expr) < 4n)) {
        return cons(null, ("Malformed " + String(hd) + " in " + ctx));
      } else {
        return xanLetOk((bv(xanParseBindSpecs(head(tail(expr)), (String(hd) + " in " + ctx))))(
          _bt(xanAuditTypedSpecs(al_at(bv, 1n), tctx, (String(hd) + " binder"), ctx)),
          _pr(xanAuditEffExpr(nth(2n, expr), bnd, tctx, ctx))
        ), xanAuditEffExprList(tail(tail(tail(expr))), xanModBindSyms(al_at(bv, 0n), bnd), tctx, ctx));
      }
    } else if (al_eq(hd, sym("lambda"))) {
      return xanLetOk((lv(xanSplitLambda(expr, ctx)))(
        _pt(xanAuditTypedSpecs(al_at(lv, 1n), tctx, "lambda parameter", ctx)),
        _rst(xanAuditRestSpec(al_at(lv, 6n), al_at(lv, 7n), tctx, ctx)),
        _rt(
          (
            al_truthy(al_at(lv, 3n))
              ? xanLetOk((rexp(xanResolveRetTypeExpr(al_at(lv, 4n), al_at(tctx, 0n), al_at(tctx, 1n), al_at(tctx, 2n), al_at(tctx, 3n), ("lambda return type in " + ctx))))(), (
                al_truthy(xanTypeIsUniqueP(rexp))
                  ? cons(null, ("Unique '!' type is forbidden in lambda return type in " + ctx + ": " + String(rexp)))
                  : cons(true, rexp)
              ))
              : cons(true, null)
          )
        )
      ), xanAuditEffExprList(al_at(lv, 5n), xanModBindSyms(al_at(lv, 0n), bnd), tctx, ctx));
    } else {
      return xanAuditEffExprList(tail(expr), bnd, tctx, ctx);
    }
  }
}

/** Audit let/par-let/let* bindings for purity, well-formedness, and duplicate parallel binders. */
function xanAuditLetBinds(binds, bnd, seqP, seen, ctx, allowed, effects, dmap, smap, vmap, tctx) {
  if ((binds === null)) {
    return cons(true, bnd);
  } else if ((!pairp(binds))) {
    return xanErrCat("Malformed let bindings in ", ctx);
  } else {
    const b = head(binds);
    const lp = ((pairp(b) && (xanProperListLen(b) === 2n)) ? xanLetLhsParts(head(b)) : null);
    if ((lp === null)) {
      return xanErrCat("Malformed let binding in ", ctx);
    } else {
      const nm = head(lp);
      if (((!al_truthy(seqP)) && seen.has(nm))) {
        return cons(null, ("Duplicate binder '" + String(nm) + "' in parallel let/par-let in " + ctx));
      } else {
        return xanLetOk((vr(xanAuditExpr(head(tail(b)), (al_truthy(seqP) ? bnd : bnd), ctx, allowed, effects, dmap, smap, vmap, tctx)))(), (() => {
          const nbnd = mapPut(bnd, nm, true);
          if (al_truthy(seqP)) {
            return xanAuditLetBinds(tail(binds), nbnd, true, seen, ctx, allowed, effects, dmap, smap, vmap, tctx);
          } else {
            return xanLetOk((rr(xanAuditLetBinds(tail(binds), bnd, null, mapPut(seen, nm, true), ctx, allowed, effects, dmap, smap, vmap, tctx)))(), cons(true, mapPut(rr, nm, true)));
          }
        })());
      }
    }
  }
}

/** Run the static purity, hygiene, and exhaustiveness audit over every expression in a list. */
function xanAuditExprList(xs, bnd, ctx, allowed, effects, dmap, smap, vmap, tctx) {
  if ((xs === null)) {
    return cons(true, null);
  } else {
    return xanLetOk((r(xanAuditExpr(head(xs), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)))(), xanAuditExprList(tail(xs), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx));
  }
}

/** Audit cond clauses, rejecting unbound 'else (Alien cond uses t) and auditing tests/bodies. */
function xanAuditCondClauses(cls, bnd, ctx, allowed, effects, dmap, smap, vmap, tctx) {
  if ((cls === null)) {
    return cons(true, null);
  } else {
    const cl = head(cls);
    if ((!(pairp(cl) && al_truthy(xanProperListP(cl)) && (xanProperListLen(cl) >= 2n)))) {
      return xanErrCat("Malformed cond clause in ", ctx);
    } else if ((al_eq(head(cl), sym("else")) && (!bnd.has(sym("else"))))) {
      return cons(null, ("Invalid cond clause in " + ctx + ": cond uses t, not unbound else"));
    } else {
      return xanLetOk((r(xanAuditExprList(cl, bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)))(), xanAuditCondClauses(tail(cls), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx));
    }
  }
}

/** Audit case branch bodies for purity and hygiene. */
function xanAuditCaseClauses(cls, bnd, ctx, allowed, effects, dmap, smap, vmap, tctx) {
  if ((cls === null)) {
    return cons(true, null);
  } else {
    const cl = head(cls);
    if ((!(pairp(cl) && al_truthy(xanProperListP(cl)) && (xanProperListLen(cl) >= 2n)))) {
      return xanErrCat("Malformed case clause in ", ctx);
    } else {
      return xanLetOk((r(xanAuditExprList(tail(cl), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)))(), xanAuditCaseClauses(tail(cls), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx));
    }
  }
}

/** Audit match clause patterns, :when guards, and bodies with pattern variables in scope. */
function xanAuditMatchClauses(cls, bnd, ctx, allowed, effects, dmap, smap, vmap, tctx) {
  if ((cls === null)) {
    return cons(true, null);
  } else {
    const sr = xanSplitMatchClause(head(cls));
    if ((al_at(sr, 0n) === null)) {
      return xanErrCat("Match error: malformed match clause in ", ctx);
    } else {
      return xanLetOk((pr(xanPatCollectVars(al_at(sr, 1n), vmap, smap, new Map(), ctx)))(), (() => {
        const pvars = xanPatVarList(al_at(sr, 1n), vmap, null);
        const abnd = xanModBindSyms(pvars, bnd);
        return xanLetOk((gr(
          (
            al_truthy(al_at(sr, 2n))
              ? xanAuditExpr(al_at(sr, 3n), abnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
              : cons(true, null)
          )
        ))(br(xanAuditExprList(al_at(sr, 4n), abnd, ctx, allowed, effects, dmap, smap, vmap, tctx))), xanAuditMatchClauses(tail(cls), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx));
      })());
    }
  }
}

/** Static purity and hygiene auditor rejecting impure ops, effectful/special value leaks, local-var calls, and non-exhaustive matches. */
function xanAuditExpr(expr, bnd, ctx, allowed, effects, dmap, smap, vmap, tctx) {
  if (vecp(expr)) {
    return cons(true, null);
  } else if ((!pairp(expr))) {
    if ((symbolp(expr) && (!(expr === null)) && (!(al_eq(expr, true))) && (!bnd.has(expr)))) {
      if ((al_truthy(xanImpureOpP(expr)) || effects.has(expr))) {
        return cons(
          null,
          ("Purity violation in " + ctx + ": effectful op/function cannot be used as value: " + String(expr))
        );
      } else if (al_truthy(xanSpecialHeadP(expr))) {
        return cons(
          null,
          ("Purity violation in " + ctx + ": special form cannot be used as bare value: " + String(expr))
        );
      } else if ((vmap.has(expr) || allowed.has(expr))) {
        return cons(true, null);
      } else {
        return cons(true, null);
      }
    } else {
      return cons(true, null);
    }
  } else if ((!al_truthy(xanProperListP(expr)))) {
    return xanErrCat("Improper call form in ", ctx);
  } else {
    const hd = head(expr);
    if ((!symbolp(hd))) {
      return cons(null, ("Purity violation in " + ctx + ": non-symbol call head"));
    } else if ((al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")) || al_eq(hd, sym("__xan_float")))) {
      return cons(true, null);
    } else if (al_truthy(xanImpureOpP(hd))) {
      return cons(null, ("Purity violation in " + ctx + ": forbidden impure form (" + String(hd) + " ...)"));
    } else if (bnd.has(hd)) {
      return cons(
        null,
        ("Hygiene violation in " + ctx + ": cannot call local variable '" + String(hd) + "' in call-head position")
      );
    } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*")))) {
      if ((xanProperListLen(expr) < 3n)) {
        return cons(null, ("Malformed " + String(hd) + " in " + ctx));
      } else {
        return xanLetOk((br(xanAuditLetBinds(head(tail(expr)), bnd, al_eq(hd, sym("let*")), new Map(), ctx, allowed, effects, dmap, smap, vmap, tctx)))(), xanAuditExprList(tail(tail(expr)), br, ctx, allowed, effects, dmap, smap, vmap, tctx));
      }
    } else if ((al_eq(hd, sym("bind")) || al_eq(hd, sym("mv-let")))) {
      if ((xanProperListLen(expr) < 4n)) {
        return cons(null, ("Malformed " + String(hd) + " in " + ctx));
      } else {
        return xanLetOk((bv(xanParseBindSpecs(head(tail(expr)), (String(hd) + " in " + ctx))))(_bt(xanAuditTypedSpecs(al_at(bv, 1n), tctx, (String(hd) + " binder"), ctx))), (() => {
          const prod = nth(2n, expr);
          return xanLetOk((pr(
            (
              (pairp(prod) && al_eq(head(prod), sym("values")) && al_truthy(xanProperListP(prod)))
                ? (
                  (tail(prod) === null)
                    ? cons(null, ("Malformed (values) in " + ctx + ": requires at least 1 argument"))
                    : xanAuditExprList(tail(prod), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
                )
                : xanAuditExpr(prod, bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
            )
          ))(), (() => {
            const nbnd = xanModBindSyms(al_at(bv, 0n), bnd);
            return xanAuditExprList(tail(tail(tail(expr))), nbnd, ctx, allowed, effects, dmap, smap, vmap, tctx);
          })());
        })());
      }
    } else if (al_eq(hd, sym("lambda"))) {
      return xanLetOk((lv(xanSplitLambda(expr, ctx)))(
        _pt(xanAuditTypedSpecs(al_at(lv, 1n), tctx, "lambda parameter", ctx)),
        _rst(xanAuditRestSpec(al_at(lv, 6n), al_at(lv, 7n), tctx, ctx)),
        _rt(
          (
            al_truthy(al_at(lv, 3n))
              ? xanLetOk((rexp(xanResolveRetTypeExpr(al_at(lv, 4n), al_at(tctx, 0n), al_at(tctx, 1n), al_at(tctx, 2n), al_at(tctx, 3n), ("lambda return type in " + ctx))))(), (
                al_truthy(xanTypeIsUniqueP(rexp))
                  ? cons(null, ("Unique '!' type is forbidden in lambda return type in " + ctx + ": " + String(rexp)))
                  : cons(true, rexp)
              ))
              : cons(true, null)
          )
        )
      ), (
        al_truthy(al_at(lv, 6n))
          ? cons(
            null,
            ("Verification error in " + ctx + ": variadic &rest lambda is not modeled in pure verification (fails closed)")
          )
          : (() => {
            const nbnd = xanModBindSyms(al_at(lv, 0n), bnd);
            return xanAuditExprList(al_at(lv, 5n), nbnd, ctx, allowed, effects, dmap, smap, vmap, tctx);
          })()
      ));
    } else if (al_eq(hd, sym("values"))) {
      if ((xanProperListLen(tail(expr)) < 1n)) {
        return cons(null, ("Malformed (values) in " + ctx + ": requires at least 1 argument"));
      } else {
        return xanAuditExprList(tail(expr), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx);
      }
    } else if (al_eq(hd, sym("cond"))) {
      return xanAuditCondClauses(tail(expr), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx);
    } else if (al_eq(hd, sym("case"))) {
      if ((xanProperListLen(expr) < 2n)) {
        return xanErrCat("Malformed case in ", ctx);
      } else {
        return xanLetOk((dk(xanCaseValidateClauses(tail(tail(expr)), null, null)))(sr(xanAuditExpr(head(tail(expr)), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx))), xanAuditCaseClauses(tail(tail(expr)), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx));
      }
    } else if (al_eq(hd, sym("match"))) {
      if ((xanProperListLen(expr) < 2n)) {
        return xanErrCat("Malformed match in ", ctx);
      } else {
        return xanLetOk((sr(xanAuditExpr(head(tail(expr)), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)))(items(xanExpandMatchClauses(tail(tail(expr)), null))), (() => {
          const hasAdt = xanItemsHasAdtP(items, vmap);
          return xanLetOk((exr(xanCheckMatchExhaust(items, hasAdt, null, null, null, null, null, null, null, new Map(), true, dmap, vmap, ctx)))(), xanAuditMatchClauses(tail(tail(expr)), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx));
        })());
      }
    } else if (effects.has(hd)) {
      return cons(
        null,
        ("Purity violation in " + ctx + ": pure code cannot call effectful function " + String(hd))
      );
    } else if ((al_truthy(xanPureSpecialP(hd)) || al_truthy(xanPureBuiltinP(hd)) || allowed.has(hd))) {
      return xanAuditExprList(tail(expr), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx);
    } else {
      return cons(
        null,
        ("Purity/verification error in " + ctx + ": disallowed or unknown op (" + String(hd) + " ...)")
      );
    }
  }
}

/**
 * Call Graph & Recursion / Mutual-Cycle Analysis
 * Collect user-defined function calls within an expression for call-graph and recursion analysis.
 */
function xanCollectCallsExpr(expr, fnmap, bnd, acc) {
  if ((!pairp(expr))) {
    return acc;
  } else if ((!al_truthy(xanProperListP(expr)))) {
    return acc;
  } else {
    const hd = head(expr);
    if ((al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")) || al_eq(hd, sym("__xan_float")))) {
      return acc;
    } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*")))) {
      const bs = head(tail(expr));
      const a1 = xanCollectCallsBinds(bs, fnmap, bnd, al_eq(hd, sym("let*")), acc);
      const nb = xanBindLetNames(bs, bnd);
      return xanCollectCallsList(tail(tail(expr)), fnmap, nb, a1);
    } else if ((al_eq(hd, sym("bind")) || al_eq(hd, sym("mv-let")))) {
      const a1 = xanCollectCallsExpr(nth(2n, expr), fnmap, bnd, acc);
      const nb = xanModBindSyms(xanExtractBinderNames(head(tail(expr)), null), bnd);
      return xanCollectCallsList(tail(tail(tail(expr))), fnmap, nb, a1);
    } else if (al_eq(hd, sym("lambda"))) {
      const nb = xanModBindSyms(xanExtractBinderNames(head(tail(expr)), null), bnd);
      const lrest = tail(tail(expr));
      const lbody = (
        (pairp(lrest) && al_truthy(xanArrowSymP(head(lrest))) && pairp(tail(lrest)))
          ? tail(tail(lrest))
          : lrest
      );
      return xanCollectCallsList(lbody, fnmap, nb, acc);
    } else if (al_eq(hd, sym("cond"))) {
      return xanCollectCallsCond(tail(expr), fnmap, bnd, acc);
    } else if (al_eq(hd, sym("case"))) {
      return xanCollectCallsCase(tail(tail(expr)), fnmap, bnd, xanCollectCallsExpr(head(tail(expr)), fnmap, bnd, acc));
    } else if (al_eq(hd, sym("match"))) {
      return xanCollectCallsMatch(tail(tail(expr)), fnmap, bnd, xanCollectCallsExpr(head(tail(expr)), fnmap, bnd, acc));
    } else {
      const a1 = ((symbolp(hd) && (!bnd.has(hd)) && fnmap.has(hd)) ? cons(hd, acc) : acc);
      return xanCollectCallsList(tail(expr), fnmap, bnd, a1);
    }
  }
}

/** Add all variable names from a let binding list into the lexical shadow map during call collection. */
function xanBindLetNames(bs, bnd) {
  if ((bs === null)) {
    return bnd;
  } else {
    return xanBindLetNames(tail(bs), mapPut(bnd, head(xanLetLhsParts(head(head(bs)))), true));
  }
}

/** Collect user function calls inside let/let* /par-let binding RHS expressions. */
function xanCollectCallsBinds(bs, fnmap, bnd, seqP, acc) {
  if ((bs === null)) {
    return acc;
  } else {
    const b = head(bs);
    const a1 = xanCollectCallsExpr(head(tail(b)), fnmap, bnd, acc);
    const nb = (al_truthy(seqP) ? mapPut(bnd, head(xanLetLhsParts(head(b))), true) : bnd);
    return xanCollectCallsBinds(tail(bs), fnmap, nb, seqP, a1);
  }
}

/** Collect user function calls across a list of expressions. */
function xanCollectCallsList(xs, fnmap, bnd, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return xanCollectCallsList(tail(xs), fnmap, bnd, xanCollectCallsExpr(head(xs), fnmap, bnd, acc));
  }
}

/** Collect user function calls across all cond clause tests and bodies. */
function xanCollectCallsCond(cls, fnmap, bnd, acc) {
  if ((cls === null)) {
    return acc;
  } else {
    return xanCollectCallsCond(tail(cls), fnmap, bnd, xanCollectCallsList(head(cls), fnmap, bnd, acc));
  }
}

/** Collect user function calls across all case branch bodies. */
function xanCollectCallsCase(cls, fnmap, bnd, acc) {
  if ((cls === null)) {
    return acc;
  } else {
    return xanCollectCallsCase(tail(cls), fnmap, bnd, xanCollectCallsList(tail(head(cls)), fnmap, bnd, acc));
  }
}

/** Collect user function calls across match :when guards and bodies. */
function xanCollectCallsMatch(cls, fnmap, bnd, acc) {
  if ((cls === null)) {
    return acc;
  } else {
    const sr = xanSplitMatchClause(head(cls));
    const __th_1 = (al_truthy(al_at(sr, 2n)) ? xanCollectCallsExpr(al_at(sr, 3n), fnmap, bnd, acc) : acc);
    const __th_2 = xanCollectCallsList(al_at(sr, 4n), fnmap, bnd, __th_1);
    return xanCollectCallsMatch(tail(cls), fnmap, bnd, __th_2);
  }
}

/** Deduplicate a list of callee symbols while preserving order. */
function xanDedupSyms(xs, seen, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else if (seen.has(head(xs))) {
    return xanDedupSyms(tail(xs), seen, acc);
  } else {
    return xanDedupSyms(tail(xs), mapPut(seen, head(xs), true), cons(head(xs), acc));
  }
}

/**
 * The purity audit already rejected calls from pure functions into effectful
 * functions. Verification also skips effectful bodies, so their edges cannot
 * affect pure recursion or contract checks.
 */
function xanBuildCg(defuns, fnmap, cg) {
  if ((defuns === null)) {
    return cg;
  } else {
    const d = head(defuns);
    if (al_eq(al_at(d, 4n), sym("effect"))) {
      return xanBuildCg(tail(defuns), fnmap, cg);
    } else {
      const nm = al_at(d, 0n);
      const bnd = xanModBindSyms(al_at(d, 1n), new Map());
      const reqs = al_at(d, 6n);
      const ens = al_at(d, 7n);
      const decs = al_at(d, 8n);
      const c0 = xanCollectCallsList(al_at(d, 9n), fnmap, bnd, null);
      const c1 = ((reqs === null) ? c0 : xanCollectCallsList(reqs, fnmap, bnd, c0));
      const c2 = ((ens === null) ? c1 : xanCollectCallsList(ens, fnmap, mapPut(bnd, sym("result"), true), c1));
      const c3 = ((decs === null) ? c2 : xanCollectCallsList(decs, fnmap, bnd, c2));
      const cs = ((tail(c3) === null) ? c3 : xanDedupSyms(c3, new Map(), null));
      return xanBuildCg(tail(defuns), fnmap, ((cs === null) ? cg : mapPut(cg, nm, cs)));
    }
  }
}

/**
 * Gabow's path-based SCC pass uses an explicit DFS stack with pending
 * edge lists and function-name finish markers. The active path holds vertices
 * awaiting a component and candidates holds possible component roots.
 */
function xanCgTrimRoots(candidates, preorder) {
  if ((cdar(candidates) > preorder)) {
    return xanCgTrimRoots(tail(candidates), preorder);
  } else {
    return candidates;
  }
}

/** Pop an entire multi-node SCC off Gabow's active stack and classify every member as 'mutual. */
function xanCgClose(active, root, seen) {
  const fn = caar(active);
  const rest = tail(active);
  const newSeen = mapPut(seen, fn, sym("mutual"));
  if (al_eq(fn, root)) {
    return cons(rest, newSeen);
  } else {
    return xanCgClose(rest, root, newSeen);
  }
}

/** Skip Gabow DFS when a function's outgoing edges all point to leaf functions with no outgoing edges. */
function xanCgNonterminalEdgeP(edges, cg) {
  return (
    (!(edges === null))
      ? (cg.has(head(edges)) ? true : xanCgNonterminalEdgeP(tail(edges), cg))
      : null
  );
}

/**
 * A positive preorder is live only within this scan. Finished vertices
 * remain memoized as 'acyclic, 'self, or 'mutual for subsequent roots.
 */
function xanCgScan(stack, cg, seen, active, candidates, preorder) {
  if ((stack === null)) {
    return seen;
  } else if ((head(stack) === null)) {
    return xanCgScan(tail(stack), cg, seen, active, candidates, preorder);
  } else if (symbolp(head(stack))) {
    const fn = head(stack);
    if ((!(al_eq(fn, caar(candidates))))) {
      return xanCgScan(tail(stack), cg, seen, active, candidates, preorder);
    } else if (al_eq(fn, caar(active))) {
      return xanCgScan(tail(stack), cg, mapPut(seen, fn, (al_truthy(member(fn, cg.get(fn))) ? sym("self") : sym("acyclic"))), tail(active), tail(candidates), preorder);
    } else {
      const closed = xanCgClose(active, fn, seen);
      return xanCgScan(tail(stack), cg, tail(closed), head(closed), tail(candidates), preorder);
    }
  } else {
    const edges = head(stack);
    const fn = head(edges);
    const rest = cons(tail(edges), tail(stack));
    const index = seen.get(fn);
    if (numberp(index)) {
      return xanCgScan(rest, cg, seen, active, xanCgTrimRoots(candidates, index), preorder);
    } else if ((index === null)) {
      const outgoing = cg.get(fn);
      if ((outgoing === null)) {
        return xanCgScan(rest, cg, seen, active, candidates, preorder);
      } else {
        const entry = cons(fn, preorder);
        return xanCgScan(cons(outgoing, cons(fn, rest)), cg, mapPut(seen, fn, preorder), cons(entry, active), cons(entry, candidates), al_wrap((preorder + 1n)));
      }
    } else {
      return xanCgScan(rest, cg, seen, active, candidates, preorder);
    }
  }
}

/** Launch Gabow's path-based SCC scan from one unvisited call-graph root function. */
function xanCgScanRoot(fn, outgoing, cg, seen) {
  if ((!(al_truthy(xanCgNonterminalEdgeP(outgoing, cg))))) {
    return seen;
  } else {
    const entry = cons(fn, 1n);
    return xanCgScan([outgoing, fn], cg, mapPut(seen, fn, 1n), [entry], [entry], 2n);
  }
}

/**
 * Valid typed signatures always have a return annotation. Untyped functions
 * are classified on demand when verification reaches them in source order.
 */
function xanCgScanTyped(defuns, cg, seen) {
  if ((defuns === null)) {
    return seen;
  } else {
    const d = head(defuns);
    const fn = al_at(d, 0n);
    const next = (
      (al_eq(al_at(d, 4n), sym("effect")) || (al_at(d, 3n) === null) || seen.has(fn))
        ? seen
        : xanCgScanRoot(fn, cg.get(fn), cg, seen)
    );
    return xanCgScanTyped(tail(defuns), cg, next);
  }
}

/** Construct a constant linear inequality k <= 0 with empty variable terms. */
function xanLinConst(k) {
  return cons(k, null);
}

/** Construct the unit linear expression 1 * x_v <= 0. */
function xanLinVar(v) {
  return cons(0n, [cons(v, 1n)]);
}

/** Construct the single-term linear expression c * x_v <= 0 (or 0 <= 0 when c = 0). */
function xanLinVarC(v, c) {
  if ((c === 0n)) {
    return cons(0n, null);
  } else {
    return cons(0n, [cons(v, c)]);
  }
}

/** Scale every sparse (var . coeff) term by an exact BigInt weight, dropping zeroed terms. */
function xanLinScaleCoeffs(cs, w, acc) {
  if ((cs === null)) {
    return reverse(acc);
  } else {
    const p = head(cs);
    const nc = (tail(p) * w);
    if ((nc === 0n)) {
      return xanLinScaleCoeffs(tail(cs), w, acc);
    } else {
      return xanLinScaleCoeffs(tail(cs), w, cons(cons(head(p), nc), acc));
    }
  }
}

/** Multiply a canonical linear inequality by an exact BigInt scalar, sharing it for unit weight. */
function xanLinScale(lin, w) {
  if ((w === 0n)) {
    return cons(0n, null);
  } else if (al_eq(w, 1n)) {
    return lin;
  } else {
    return cons((head(lin) * w), xanLinScaleCoeffs(tail(lin), w, null));
  }
}

/** Merge two ascending sparse variable-coefficient lists by exact BigInt addition, cancelling zeroes. */
function xanLinMergeCoeffs(a, b, acc) {
  if ((a === null)) {
    return xanRevAppend(acc, b);
  } else if ((b === null)) {
    return xanRevAppend(acc, a);
  } else {
    const pa = head(a);
    const pb = head(b);
    const va = head(pa);
    const vb = head(pb);
    if ((va < vb)) {
      return xanLinMergeCoeffs(tail(a), b, cons(pa, acc));
    } else if ((va > vb)) {
      return xanLinMergeCoeffs(a, tail(b), cons(pb, acc));
    } else {
      const sc = (tail(pa) + tail(pb));
      if ((sc === 0n)) {
        return xanLinMergeCoeffs(tail(a), tail(b), acc);
      } else {
        return xanLinMergeCoeffs(tail(a), tail(b), cons(cons(va, sc), acc));
      }
    }
  }
}

/** Add two canonical linear inequalities using exact BigInt arithmetic. */
function xanLinAdd(l1, l2) {
  return cons((head(l1) + head(l2)), xanLinMergeCoeffs(tail(l1), tail(l2), null));
}

/** Negate ordered exact nonzero coefficients, sharing the last result cell with the final list. */
function xanLinNegCoeffs(cs, acc) {
  if ((cs === null)) {
    return reverse(acc);
  } else {
    const p = head(cs);
    const neg = cons(head(p), (0n - tail(p)));
    const rem = tail(cs);
    if ((rem === null)) {
      return xanRevAppend(acc, [neg]);
    } else {
      return xanLinNegCoeffs(rem, cons(neg, acc));
    }
  }
}

/** Negate a canonical linear form directly: exact negation cannot introduce zero coefficients. */
function xanLinNeg(l) {
  return cons((0n - head(l)), xanLinNegCoeffs(tail(l), null));
}

/** Subtract two canonical linear forms (l1 - l2) in exact BigInt arithmetic. */
function xanLinSub(l1, l2) {
  return xanLinAdd(l1, xanLinNeg(l2));
}

/** Return true if a canonical linear inequality is a constant contradiction (c0 <= 0 with c0 > 0). */
function xanLinIsContraP(l) {
  return (al_bool((tail(l) === null)) && al_bool((head(l) > 0n)));
}

/** Return true if a canonical linear inequality is a trivial tautology (c0 <= 0 with c0 <= 0). */
function xanLinIsTautP(l) {
  return (al_bool((tail(l) === null)) && al_bool((head(l) <= 0n)));
}

/** Look up the exact BigInt coefficient of a variable in an ascending sparse coefficient list. */
function xanLinCoeff(cs, v) {
  if ((cs === null)) {
    return 0n;
  } else {
    const p = head(cs);
    if ((head(p) === v)) {
      return tail(p);
    } else if ((head(p) > v)) {
      return 0n;
    } else {
      return xanLinCoeff(tail(cs), v);
    }
  }
}

/** Return the gcd across sparse coefficients, stopping at a unit coefficient. */
function xanLinCoeffsGcd(cs, g) {
  if ((cs === null)) {
    return g;
  } else {
    const c = tail(head(cs));
    if ((al_eq(c, 1n) || al_eq(c, -1n))) {
      return 1n;
    } else {
      const ng = xanGcd(g, c);
      if ((ng === 1n)) {
        return 1n;
      } else {
        return xanLinCoeffsGcd(tail(cs), ng);
      }
    }
  }
}

/** Verify that a positive divisor d evenly divides every variable coefficient of a linear form. */
function xanLinAllDivP(cs, d) {
  if ((cs === null)) {
    return true;
  } else if ((al_mod(tail(head(cs)), d) === 0n)) {
    return xanLinAllDivP(tail(cs), d);
  } else {
    return null;
  }
}

/** Divide every variable coefficient by an exact common divisor d. */
function xanLinDivCoeffs(cs, d, acc) {
  if ((cs === null)) {
    return reverse(acc);
  } else {
    const p = head(cs);
    return xanLinDivCoeffs(tail(cs), d, cons(cons(head(p), al_div(tail(p), d)), acc));
  }
}

/** Exact CG integer division cut: requires d > 0 and d | c_i for all i */
function xanLinCgDiv(l, d) {
  if (((d <= 0n) || (!(al_truthy(xanLinAllDivP(tail(l), d)))))) {
    return null;
  } else {
    return cons(xanCeilDiv(head(l), d), xanLinDivCoeffs(tail(l), d, null));
  }
}

/**
 * Check structural validity of linear form against terms table (all vars must be int terms)
 * Look up the semantic kind of a term ID in the terms table (mul/fdiv/fmod are always 'int).
 */
function xanTermKind(v, terms) {
  if (((!numberp(v)) || (!terms.has(v)))) {
    return null;
  } else {
    const d = terms.get(v);
    const tag = al_at(d, 0n);
    if ((al_eq(tag, sym("mul")) ||
      al_eq(tag, sym("fdiv-c")) ||
      al_eq(tag, sym("fmod-c")) ||
      al_eq(tag, sym("fdiv")) ||
      al_eq(tag, sym("fmod")))) {
      return sym("int");
    } else if (al_eq(tag, sym("var"))) {
      return al_at(d, 2n);
    } else if (al_eq(tag, sym("app"))) {
      return al_at(d, 3n);
    } else {
      return null;
    }
  }
}

/** Return true if a term ID denotes an integer-typed symbolic term. */
function xanTermIsIntP(v, terms) {
  return al_eq(xanTermKind(v, terms), sym("int"));
}

/** Kernel check verifying sparse coefficients are strictly ascending, non-zero, and reference int terms. */
function xanLinValidCoeffsP(cs, prev, terms) {
  if ((cs === null)) {
    return true;
  } else if ((!pairp(cs))) {
    return null;
  } else {
    const p = head(cs);
    if ((!(pairp(p) &&
      numberp(head(p)) &&
      numberp(tail(p)) &&
      (!(tail(p) === 0n)) &&
      ((prev === null) || (prev < head(p))) &&
      al_truthy(xanTermIsIntP(head(p), terms))))) {
      return null;
    } else {
      return xanLinValidCoeffsP(tail(cs), head(p), terms);
    }
  }
}

/** Kernel check verifying a linear inequality is canonically well-formed over integer terms. */
function xanLinValidP(l, terms) {
  return (pairp(l) ? (numberp(head(l)) ? xanLinValidCoeffsP(tail(l), null, terms) : null) : null);
}

/** Pure lexicographic order on sparse monomials (guarantees multiplicative monotonicity over Z[x]). */
function xanMonoCmp(m1, m2) {
  if (((m1 === null) && (m2 === null))) {
    return 0n;
  } else if ((m1 === null)) {
    return -1n;
  } else if ((m2 === null)) {
    return 1n;
  } else {
    const p1 = head(m1);
    const p2 = head(m2);
    const v1 = head(p1);
    const v2 = head(p2);
    const e1 = tail(p1);
    const e2 = tail(p2);
    if ((v1 < v2)) {
      return 1n;
    } else if ((v1 > v2)) {
      return -1n;
    } else if ((e1 < e2)) {
      return -1n;
    } else if ((e1 > e2)) {
      return 1n;
    } else {
      return xanMonoCmp(tail(m1), tail(m2));
    }
  }
}

/** Multiply two canonical sparse monomials by adding exponents of shared variables. */
function xanMonoMul(m1, m2, acc) {
  if ((m1 === null)) {
    return xanRevAppend(acc, m2);
  } else if ((m2 === null)) {
    return xanRevAppend(acc, m1);
  } else {
    const p1 = head(m1);
    const p2 = head(m2);
    const v1 = head(p1);
    const v2 = head(p2);
    if ((v1 < v2)) {
      return xanMonoMul(tail(m1), m2, cons(p1, acc));
    } else if ((v1 > v2)) {
      return xanMonoMul(m1, tail(m2), cons(p2, acc));
    } else {
      return xanMonoMul(tail(m1), tail(m2), cons(cons(v1, (tail(p1) + tail(p2))), acc));
    }
  }
}

/** Construct a constant multivariate integer polynomial (nil for 0). */
function xanPolyConst(k) {
  if ((k === 0n)) {
    return null;
  } else {
    return [cons(null, k)];
  }
}

/** Construct a single-variable linear polynomial x_v over Z. */
function xanPolyVar(v) {
  return [cons([cons(v, 1n)], 1n)];
}

/** Add two canonical lex-sorted multivariate polynomials over Z, cancelling zero terms. */
function xanPolyAdd(p1, p2, acc) {
  if ((p1 === null)) {
    return xanRevAppend(acc, p2);
  } else if ((p2 === null)) {
    return xanRevAppend(acc, p1);
  } else {
    const t1 = head(p1);
    const t2 = head(p2);
    const c = xanMonoCmp(head(t1), head(t2));
    if ((c < 0n)) {
      return xanPolyAdd(tail(p1), p2, cons(t1, acc));
    } else if ((c > 0n)) {
      return xanPolyAdd(p1, tail(p2), cons(t2, acc));
    } else {
      const sc = (tail(t1) + tail(t2));
      if ((sc === 0n)) {
        return xanPolyAdd(tail(p1), tail(p2), acc);
      } else {
        return xanPolyAdd(tail(p1), tail(p2), cons(cons(head(t1), sc), acc));
      }
    }
  }
}

/** Multiply every term of a multivariate polynomial by an exact BigInt scalar. */
function xanPolyScale(p, k, acc) {
  if (((k === 0n) || (p === null))) {
    return reverse(acc);
  } else {
    const t0 = head(p);
    return xanPolyScale(tail(p), k, cons(cons(head(t0), (tail(t0) * k)), acc));
  }
}

/** Negate a multivariate integer polynomial. */
function xanPolyNeg(p) {
  return xanPolyScale(p, -1n, null);
}

/** Subtract two multivariate integer polynomials (p1 - p2). */
function xanPolySub(p1, p2) {
  return xanPolyAdd(p1, xanPolyNeg(p2), null);
}

/** Multiply a polynomial by a single (monomial, coefficient) term while preserving lex order. */
function xanPolyMulTerm(m, k, p, acc) {
  if ((p === null)) {
    return reverse(acc);
  } else {
    const t0 = head(p);
    return xanPolyMulTerm(m, k, tail(p), cons(cons(xanMonoMul(m, head(t0), null), (k * tail(t0))), acc));
  }
}

/** Accumulate partial term products for multivariate polynomial multiplication. */
function xanPolyMulLoop(p1, p2, acc) {
  if ((p1 === null)) {
    return acc;
  } else {
    const t0 = head(p1);
    const prod = xanPolyMulTerm(head(t0), tail(t0), p2, null);
    return xanPolyMulLoop(tail(p1), p2, xanPolyAdd(acc, prod, null));
  }
}

/** Multiply two canonical multivariate integer polynomials over Z. */
function xanPolyMul(p1, p2) {
  if (((p1 === null) || (p2 === null))) {
    return null;
  } else {
    return xanPolyMulLoop(p1, p2, null);
  }
}

/**
 * Standalone Kernel Check for Pure Ring Polynomial Laws (law / bidi-law / verify-theorem)
 * Kernel check ensuring a polynomial law variable or let binder is a non-reserved symbol.
 */
function xanKPolyValidBinderP(s) {
  return (
    symbolp(s) &&
    (
      al_bool((!(s === null))) &&
      (al_bool((!(al_eq(s, true)))) && al_bool((!al_truthy(xanReservedOpP(s)))))
    )
  );
}

/** Kernel ring evaluator compiling a pure (+, -, *, let, let*, progn) AST into a canonical polynomial over Z. */
function xanKPolyOfAst(expr, env) {
  if (numberp(expr)) {
    return cons(true, xanPolyConst(expr));
  } else if (symbolp(expr)) {
    if (((!(expr === null)) && (!(al_eq(expr, true))) && env.has(expr))) {
      return cons(true, env.get(expr));
    } else {
      return cons(null, "unbound variable in polynomial law");
    }
  } else if ((pairp(expr) && al_truthy(xanProperListP(expr)) && symbolp(head(expr)))) {
    const hd = head(expr);
    const args = tail(expr);
    const n = xanProperListLen(args);
    if (env.has(hd)) {
      return xanErrCat("local variable cannot be called in polynomial law: ", String(hd));
    } else if (al_eq(hd, sym("+"))) {
      if ((n < 2n)) {
        return cons(null, "bad + arity");
      } else {
        return xanKPolyFoldAdd(args, env, null);
      }
    } else if (al_eq(hd, sym("*"))) {
      if ((n < 2n)) {
        return cons(null, "bad * arity");
      } else {
        return xanKPolyFoldMul(args, env, xanPolyConst(1n));
      }
    } else if (al_eq(hd, sym("-"))) {
      if ((n === 1n)) {
        return xanLetOk((r(xanKPolyOfAst(head(args), env)))(), cons(true, xanPolyNeg(r)));
      } else if ((n >= 2n)) {
        return xanLetOk((r0(xanKPolyOfAst(head(args), env)))(), xanKPolyFoldSub(tail(args), env, r0));
      } else {
        return cons(null, "bad - arity");
      }
    } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")))) {
      if (((n < 2n) || (!al_truthy(xanProperListP(head(args)))))) {
        return cons(null, "malformed let in law");
      } else {
        return xanLetOk((br(xanKPolyEvalParBinds(head(args), env, env, new Map())))(), xanKPolyProgn(tail(args), br));
      }
    } else if (al_eq(hd, sym("let*"))) {
      if (((n < 2n) || (!al_truthy(xanProperListP(head(args)))))) {
        return cons(null, "malformed let* in law");
      } else {
        return xanLetOk((br(xanKPolyEvalSeqBinds(head(args), env)))(), xanKPolyProgn(tail(args), br));
      }
    } else if ((al_eq(hd, sym("progn")) || al_eq(hd, sym("with-arena")))) {
      if ((args === null)) {
        return cons(null, "empty progn");
      } else {
        return xanKPolyProgn(args, env);
      }
    } else {
      return xanErrCat("non-polynomial op in law: ", String(hd));
    }
  } else {
    return cons(null, "non-polynomial expr in law");
  }
}

/** Fold n-ary addition into a canonical polynomial in the kernel ring checker. */
function xanKPolyFoldAdd(args, env, acc) {
  if ((args === null)) {
    return cons(true, acc);
  } else {
    return xanLetOk((r(xanKPolyOfAst(head(args), env)))(), xanKPolyFoldAdd(tail(args), env, xanPolyAdd(acc, r, null)));
  }
}

/** Fold n-ary multiplication into a canonical polynomial in the kernel ring checker. */
function xanKPolyFoldMul(args, env, acc) {
  if ((args === null)) {
    return cons(true, acc);
  } else {
    return xanLetOk((r(xanKPolyOfAst(head(args), env)))(), xanKPolyFoldMul(tail(args), env, xanPolyMul(acc, r)));
  }
}

/** Fold left-associative subtraction into a canonical polynomial in the kernel ring checker. */
function xanKPolyFoldSub(args, env, acc) {
  if ((args === null)) {
    return cons(true, acc);
  } else {
    return xanLetOk((r(xanKPolyOfAst(head(args), env)))(), xanKPolyFoldSub(tail(args), env, xanPolySub(acc, r)));
  }
}

/** Evaluate parallel let/par-let bindings in the kernel ring evaluator while rejecting duplicate binders. */
function xanKPolyEvalParBinds(bs, evalEnv, outEnv, seen) {
  if ((bs === null)) {
    return cons(true, outEnv);
  } else {
    const b = head(bs);
    if ((!(pairp(b) && (xanProperListLen(b) === 2n) && al_truthy(xanKPolyValidBinderP(head(b)))))) {
      return cons(null, "bad let binding");
    } else if (seen.has(head(b))) {
      return cons(null, "duplicate let binder");
    } else {
      return xanLetOk((vr(xanKPolyOfAst(head(tail(b)), evalEnv)))(), xanKPolyEvalParBinds(tail(bs), evalEnv, mapPut(outEnv, head(b), vr), mapPut(seen, head(b), true)));
    }
  }
}

/** Evaluate sequential let* bindings in the kernel ring evaluator. */
function xanKPolyEvalSeqBinds(bs, env) {
  if ((bs === null)) {
    return cons(true, env);
  } else {
    const b = head(bs);
    if ((!(pairp(b) && (xanProperListLen(b) === 2n) && al_truthy(xanKPolyValidBinderP(head(b)))))) {
      return cons(null, "bad let* binding");
    } else {
      return xanLetOk((vr(xanKPolyOfAst(head(tail(b)), env)))(), xanKPolyEvalSeqBinds(tail(bs), mapPut(env, head(b), vr)));
    }
  }
}

/** Evaluate a progn/with-arena sequence in the kernel ring evaluator, checking every expression. */
function xanKPolyProgn(xs, env) {
  if ((tail(xs) === null)) {
    return xanKPolyOfAst(head(xs), env);
  } else {
    return xanLetOk((r(xanKPolyOfAst(head(xs), env)))(), xanKPolyProgn(tail(xs), env));
  }
}

/** Map distinct law variables to fresh polynomial indeterminate IDs for kernel ring checking. */
function xanKMakePolyEnv(vars, idx, env) {
  if ((vars === null)) {
    return cons(true, env);
  } else if ((!pairp(vars))) {
    return cons(null, null);
  } else {
    const v = head(vars);
    if (((!al_truthy(xanKPolyValidBinderP(v))) || env.has(v))) {
      return cons(null, null);
    } else {
      return xanKMakePolyEnv(tail(vars), al_wrap((idx + 1n)), mapPut(env, v, xanPolyVar(idx)));
    }
  }
}

/** Zero-trust kernel check certifying a ring identity (law/bidi-law/verify-theorem) by canonical polynomial equality. */
function xanKCheckPolyLaw(vars, lhs, rhs) {
  const er = xanKMakePolyEnv(vars, 0n, new Map());
  if ((head(er) === null)) {
    return null;
  } else {
    const env = tail(er);
    const pl = xanKPolyOfAst(lhs, env);
    const pr = xanKPolyOfAst(rhs, env);
    return (al_truthy(head(pl)) ? (al_truthy(head(pr)) ? al_equal(tail(pl), tail(pr)) : null) : null);
  }
}

/** Kernel check for polynomial identity over bank + terms definitions */
function xanKPolyOfLinRhs(v, c0, cs, pmap) {
  return xanKPolyLinLoop(v, cs, pmap, xanPolyConst((0n - c0)));
}

/** Substitute existing polynomial definitions into the remaining terms of a linear equality RHS. */
function xanKPolyLinLoop(v, cs, pmap, acc) {
  if ((cs === null)) {
    return acc;
  } else {
    const p = head(cs);
    const u = head(p);
    const c = tail(p);
    if ((u === v)) {
      return xanKPolyLinLoop(v, tail(cs), pmap, acc);
    } else {
      const pu = al_map_get_or(pmap, u, xanPolyVar(u));
      const term = xanPolyScale(pu, (0n - c), null);
      return xanKPolyLinLoop(v, tail(cs), pmap, xanPolyAdd(acc, term, null));
    }
  }
}

/** Zero-trust kernel replayer verifying acyclic lin-def and mul-def polynomial substitutions against the CG bank. */
function xanKPolyReplayDefs(steps, bank, bankN, terms, pmap) {
  if ((steps === null)) {
    return cons(true, pmap);
  } else {
    const st = head(steps);
    const tag = (pairp(st) ? head(st) : null);
    if ((al_eq(tag, sym("lin-def")) && (xanProperListLen(st) === 4n))) {
      const v = nth(1n, st);
      const i1 = nth(2n, st);
      const i2 = nth(3n, st);
      if (((!numberp(v)) ||
        pmap.has(v) ||
        (!(al_truthy(xanTermIsIntP(v, terms)))) ||
        (!numberp(i1)) ||
        (!numberp(i2)) ||
        (i1 < 0n) ||
        (i1 >= bankN) ||
        (i2 < 0n) ||
        (i2 >= bankN))) {
        return cons(null, null);
      } else {
        const l1 = bank.get(i1);
        const l2 = bank.get(i2);
        const s = xanLinAdd(l1, l2);
        if (((head(s) === 0n) && (tail(s) === null) && (xanLinCoeff(tail(l1), v) === 1n))) {
          const pv = xanKPolyOfLinRhs(v, head(l1), tail(l1), pmap);
          return xanKPolyReplayDefs(tail(steps), bank, bankN, terms, mapPut(pmap, v, pv));
        } else {
          return cons(null, null);
        }
      }
    } else if ((al_eq(tag, sym("mul-def")) && (xanProperListLen(st) === 2n))) {
      const v = nth(1n, st);
      if (((!numberp(v)) || pmap.has(v) || (!terms.has(v)))) {
        return cons(null, null);
      } else {
        const td = terms.get(v);
        if ((!(al_eq(al_at(td, 0n), sym("mul"))))) {
          return cons(null, null);
        } else {
          const va = al_at(td, 1n);
          const vb = al_at(td, 2n);
          if (((va === v) ||
            (vb === v) ||
            (!(al_truthy(xanTermIsIntP(va, terms)))) ||
            (!(al_truthy(xanTermIsIntP(vb, terms)))))) {
            return cons(null, null);
          } else {
            const pa = al_map_get_or(pmap, va, xanPolyVar(va));
            const pb = al_map_get_or(pmap, vb, xanPolyVar(vb));
            const pv = xanPolyMul(pa, pb);
            return xanKPolyReplayDefs(tail(steps), bank, bankN, terms, mapPut(pmap, v, pv));
          }
        }
      }
    } else {
      return cons(null, null);
    }
  }
}

/** Zero-trust kernel check proving v1 = v2 via replayed linear and multiplicative polynomial definitions. */
function xanKCheckPolyDefEq(bank, bankN, terms, v1, v2, defSteps) {
  if (((!(al_truthy(xanTermIsIntP(v1, terms)))) ||
    (!(al_truthy(xanTermIsIntP(v2, terms)))) ||
    (!al_truthy(xanProperListP(defSteps))))) {
    return null;
  } else {
    const r = xanKPolyReplayDefs(defSteps, bank, bankN, terms, new Map());
    if ((head(r) === null)) {
      return null;
    } else {
      const pmap = tail(r);
      const p1 = al_map_get_or(pmap, v1, xanPolyVar(v1));
      const p2 = al_map_get_or(pmap, v2, xanPolyVar(v2));
      return al_equal(p1, p2);
    }
  }
}

/** Helper: check if pair (t1 . t2) or (t2 . t1) is in list of pairs (exact BigInt =) */
function xanPairMemSymP(xs, a, b) {
  if ((xs === null)) {
    return null;
  } else {
    const p = head(xs);
    if ((((head(p) === a) && (tail(p) === b)) || ((head(p) === b) && (tail(p) === a)))) {
      return true;
    } else {
      return xanPairMemSymP(tail(xs), a, b);
    }
  }
}

/** Return true for exact integer vector kinds (i64vec, i32vec, u8vec), excluding quantizing f32vec. */
function xanExactIntVecKindP(vt) {
  return (al_eq(vt, sym("i64vec")) || (al_eq(vt, sym("i32vec")) || al_eq(vt, sym("u8vec"))));
}

/** Kernel check proving two terms are semantically disjoint (distinct ADT ctors, bool lits, or exact str/sym lits). */
function xanTermsDisjointP(t1, t2, terms) {
  if (((!numberp(t1)) || (!numberp(t2)) || (!terms.has(t1)) || (!terms.has(t2)))) {
    return null;
  } else {
    const d1 = terms.get(t1);
    const d2 = terms.get(t2);
    if ((al_eq(al_at(d1, 0n), sym("app")) && al_eq(al_at(d2, 0n), sym("app")))) {
      const op1 = al_at(d1, 1n);
      const op2 = al_at(d2, 1n);
      if ((pairp(op1) && al_eq(head(op1), sym("ctor")) && pairp(op2) && al_eq(head(op2), sym("ctor")))) {
        return al_bool((!(al_eq(tail(op1), tail(op2)))));
      } else if ((pairp(op1) &&
        al_eq(head(op1), sym("bool-lit")) &&
        pairp(op2) &&
        al_eq(head(op2), sym("bool-lit")))) {
        return al_bool((!(al_eq(tail(op1), tail(op2)))));
      } else if ((pairp(op1) && al_eq(head(op1), sym("lit")) && pairp(op2) && al_eq(head(op2), sym("lit")))) {
        const k1 = al_at(d1, 3n);
        const k2 = al_at(d2, 3n);
        return (
          (al_eq(k1, sym("str")) || al_eq(k1, sym("sym"))) &&
          (al_eq(k1, k2) && al_bool((!(al_equal(tail(op1), tail(op2))))))
        );
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/**
 * Kernel Term-Equality Checker (xan-k-check-teq) -- enforces matching term kinds + exact int checks
 * Kernel helper verifying pointwise term-equality proofs across argument lists for congruence.
 */
function xanKCheckTeqList(hypsLe, hypsTeq, terms, pfs, a1, a2, depth) {
  if (((pfs === null) && (a1 === null) && (a2 === null))) {
    return true;
  } else if (((!pairp(pfs)) || (!pairp(a1)) || (!pairp(a2)))) {
    return null;
  } else {
    return (
      al_truthy(xanKCheckTeq(hypsLe, hypsTeq, terms, head(pfs), head(a1), head(a2), al_wrap((depth + 1n))))
        ? xanKCheckTeqList(hypsLe, hypsTeq, terms, tail(pfs), tail(a1), tail(a2), depth)
        : null
    );
  }
}

/** Zero-trust kernel checker for term-equality proofs (refl, hyp, sym, trans, congr, lia-eq, struct-proj, vec axioms, ctor-inj). */
function xanKCheckTeq(hypsLe, hypsTeq, terms, pf, t1, t2, depth) {
  if (((depth > 64n) ||
    (!pairp(pf)) ||
    (!al_truthy(xanProperListP(pf))) ||
    (!numberp(t1)) ||
    (!numberp(t2)) ||
    (!terms.has(t1)) ||
    (!terms.has(t2)) ||
    (!(al_equal(xanTermKind(t1, terms), xanTermKind(t2, terms)))))) {
    return null;
  } else {
    const tag = head(pf);
    if (al_eq(tag, sym("refl"))) {
      return al_bool((t1 === t2));
    } else if (al_eq(tag, sym("hyp"))) {
      return xanPairMemSymP(hypsTeq, t1, t2);
    } else if ((al_eq(tag, sym("sym")) && (xanProperListLen(pf) === 2n))) {
      return xanKCheckTeq(hypsLe, hypsTeq, terms, head(tail(pf)), t2, t1, al_wrap((depth + 1n)));
    } else if ((al_eq(tag, sym("trans")) && (xanProperListLen(pf) === 4n))) {
      const mid = nth(1n, pf);
      return (
        numberp(mid)
          ? (
            terms.has(mid)
              ? (
                al_truthy(xanKCheckTeq(hypsLe, hypsTeq, terms, nth(2n, pf), t1, mid, al_wrap((depth + 1n))))
                  ? xanKCheckTeq(hypsLe, hypsTeq, terms, nth(3n, pf), mid, t2, al_wrap((depth + 1n)))
                  : null
              )
              : null
          )
          : null
      );
    } else if ((al_eq(tag, sym("congr")) && (xanProperListLen(pf) === 2n))) {
      const d1 = terms.get(t1);
      const d2 = terms.get(t2);
      return (
        al_eq(al_at(d1, 0n), sym("app"))
          ? (
            al_eq(al_at(d2, 0n), sym("app"))
              ? (
                al_equal(al_at(d1, 1n), al_at(d2, 1n))
                  ? (
                    al_truthy(xanProperListP(head(tail(pf))))
                      ? xanKCheckTeqList(hypsLe, hypsTeq, terms, head(tail(pf)), al_at(d1, 2n), al_at(d2, 2n), depth)
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      );
    } else if ((al_eq(tag, sym("lia-eq")) && (xanProperListLen(pf) === 3n))) {
      if ((!(al_truthy(xanTermIsIntP(t1, terms)) && al_truthy(xanTermIsIntP(t2, terms))))) {
        return null;
      } else {
        const ltIneq = xanLinAdd(xanLinSub(xanLinVar(t1), xanLinVar(t2)), xanLinConst(1n));
        const gtIneq = xanLinAdd(xanLinSub(xanLinVar(t2), xanLinVar(t1)), xanLinConst(1n));
        return (
          al_truthy(xanKCheckRefutation(cons(ltIneq, hypsLe), hypsTeq, null, terms, nth(1n, pf), al_wrap((depth + 1n))))
            ? xanKCheckRefutation(cons(gtIneq, hypsLe), hypsTeq, null, terms, nth(2n, pf), al_wrap((depth + 1n)))
            : null
        );
      }
    } else if ((al_eq(tag, sym("struct-proj")) && (xanProperListLen(pf) === 2n))) {
      const idx = head(tail(pf));
      const d1 = terms.get(t1);
      if ((!(numberp(idx) &&
        (idx >= 0n) &&
        al_eq(al_at(d1, 0n), sym("app")) &&
        pairp(al_at(d1, 1n)) &&
        al_eq(head(al_at(d1, 1n)), sym("sget")) &&
        (xanProperListLen(al_at(d1, 2n)) === 1n)))) {
        return null;
      } else {
        const op1 = tail(al_at(d1, 1n));
        const sn1 = head(op1);
        const fi1 = tail(op1);
        const arg = head(al_at(d1, 2n));
        if ((!((fi1 === idx) && terms.has(arg)))) {
          return null;
        } else {
          const da = terms.get(arg);
          return (
            al_eq(al_at(da, 0n), sym("app")) &&
            (
              pairp(al_at(da, 1n)) &&
              (
                al_eq(head(al_at(da, 1n)), sym("smake")) &&
                (
                  al_eq(tail(al_at(da, 1n)), sn1) &&
                  (al_bool((idx < xanProperListLen(al_at(da, 2n)))) && al_bool((nth(idx, al_at(da, 2n)) === t2)))
                )
              )
            )
          );
        }
      }
    } else if ((al_eq(tag, sym("vec-ref-set-same")) && (xanProperListLen(pf) === 5n))) {
      const eqIj = nth(1n, pf);
      const vlenId = nth(2n, pf);
      const certGe0 = nth(3n, pf);
      const certLt = nth(4n, pf);
      const d1 = terms.get(t1);
      if ((!(al_eq(al_at(d1, 0n), sym("app")) &&
        pairp(al_at(d1, 1n)) &&
        al_eq(head(al_at(d1, 1n)), sym("vref")) &&
        al_truthy(xanExactIntVecKindP(tail(al_at(d1, 1n)))) &&
        (xanProperListLen(al_at(d1, 2n)) === 2n)))) {
        return null;
      } else {
        const vt = tail(al_at(d1, 1n));
        const vs = nth(0n, al_at(d1, 2n));
        const j = nth(1n, al_at(d1, 2n));
        if ((!(terms.has(vs) &&
          terms.has(vlenId) &&
          al_truthy(xanTermIsIntP(j, terms)) &&
          al_truthy(xanTermIsIntP(vlenId, terms))))) {
          return null;
        } else {
          const ds = terms.get(vs);
          const dl = terms.get(vlenId);
          if ((!(al_eq(al_at(ds, 0n), sym("app")) &&
            pairp(al_at(ds, 1n)) &&
            al_eq(head(al_at(ds, 1n)), sym("vset")) &&
            al_eq(tail(al_at(ds, 1n)), vt) &&
            (xanProperListLen(al_at(ds, 2n)) === 3n) &&
            al_eq(al_at(dl, 0n), sym("app")) &&
            al_eq(al_at(dl, 1n), sym("vlen")) &&
            (xanProperListLen(al_at(dl, 2n)) === 1n) &&
            (head(al_at(dl, 2n)) === nth(0n, al_at(ds, 2n)))))) {
            return null;
          } else {
            const i = nth(1n, al_at(ds, 2n));
            const x = nth(2n, al_at(ds, 2n));
            return (
              (x === t2)
                ? (
                  al_truthy(xanTermIsIntP(i, terms))
                    ? (
                      al_truthy(xanTermIsIntP(x, terms))
                        ? (
                          al_truthy(xanKCheckTeq(hypsLe, hypsTeq, terms, eqIj, i, j, al_wrap((depth + 1n))))
                            ? (
                              al_truthy(xanKCheckRefutation(cons(xanLinAdd(xanLinVar(i), xanLinConst(1n)), hypsLe), hypsTeq, null, terms, certGe0, al_wrap((depth + 1n))))
                                ? xanKCheckRefutation(cons(xanLinSub(xanLinVar(vlenId), xanLinVar(i)), hypsLe), hypsTeq, null, terms, certLt, al_wrap((depth + 1n)))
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
        }
      }
    } else if ((al_eq(tag, sym("vec-ref-make")) && (xanProperListLen(pf) === 3n))) {
      const certGe0 = nth(1n, pf);
      const certLt = nth(2n, pf);
      const d1 = terms.get(t1);
      if ((!(al_eq(al_at(d1, 0n), sym("app")) &&
        pairp(al_at(d1, 1n)) &&
        al_eq(head(al_at(d1, 1n)), sym("vref")) &&
        al_truthy(xanExactIntVecKindP(tail(al_at(d1, 1n)))) &&
        (xanProperListLen(al_at(d1, 2n)) === 2n)))) {
        return null;
      } else {
        const vt = tail(al_at(d1, 1n));
        const vm = nth(0n, al_at(d1, 2n));
        const j = nth(1n, al_at(d1, 2n));
        if ((!(terms.has(vm) && al_truthy(xanTermIsIntP(j, terms))))) {
          return null;
        } else {
          const dm = terms.get(vm);
          if ((!(al_eq(al_at(dm, 0n), sym("app")) &&
            pairp(al_at(dm, 1n)) &&
            al_eq(head(al_at(dm, 1n)), sym("vmake")) &&
            al_eq(tail(al_at(dm, 1n)), vt) &&
            (xanProperListLen(al_at(dm, 2n)) === 2n)))) {
            return null;
          } else {
            const n = nth(0n, al_at(dm, 2n));
            const x = nth(1n, al_at(dm, 2n));
            return (
              (x === t2)
                ? (
                  al_truthy(xanTermIsIntP(n, terms))
                    ? (
                      al_truthy(xanTermIsIntP(x, terms))
                        ? (
                          al_truthy(xanKCheckRefutation(cons(xanLinAdd(xanLinVar(j), xanLinConst(1n)), hypsLe), hypsTeq, null, terms, certGe0, al_wrap((depth + 1n))))
                            ? xanKCheckRefutation(cons(xanLinSub(xanLinVar(n), xanLinVar(j)), hypsLe), hypsTeq, null, terms, certLt, al_wrap((depth + 1n)))
                            : null
                        )
                        : null
                    )
                    : null
                )
                : null
            );
          }
        }
      }
    } else if ((al_eq(tag, sym("ctor-inj")) && (xanProperListLen(pf) === 5n))) {
      const c1 = nth(1n, pf);
      const c2 = nth(2n, pf);
      const idx = nth(3n, pf);
      const eqC = nth(4n, pf);
      if ((!(numberp(c1) && numberp(c2) && terms.has(c1) && terms.has(c2) && numberp(idx) && (idx >= 0n)))) {
        return null;
      } else {
        const d1 = terms.get(c1);
        const d2 = terms.get(c2);
        return (
          al_eq(al_at(d1, 0n), sym("app"))
            ? (
              al_eq(al_at(d2, 0n), sym("app"))
                ? (
                  pairp(al_at(d1, 1n))
                    ? (
                      al_eq(head(al_at(d1, 1n)), sym("ctor"))
                        ? (
                          al_equal(al_at(d1, 1n), al_at(d2, 1n))
                            ? (
                              (idx < xanProperListLen(al_at(d1, 2n)))
                                ? (
                                  (idx < xanProperListLen(al_at(d2, 2n)))
                                    ? (
                                      (nth(idx, al_at(d1, 2n)) === t1)
                                        ? (
                                          (nth(idx, al_at(d2, 2n)) === t2)
                                            ? xanKCheckTeq(hypsLe, hypsTeq, terms, eqC, c1, c2, al_wrap((depth + 1n)))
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
    } else {
      return null;
    }
  }
}

/**
 * Kernel CG Bank Loader & Step Replayer
 * Load initial linear inequality hypotheses into the kernel's 0-indexed CG proof bank.
 */
function xanKLoadBank(hyps, idx, bank) {
  if ((hyps === null)) {
    return cons(idx, bank);
  } else {
    return xanKLoadBank(tail(hyps), al_wrap((idx + 1n)), mapPut(bank, idx, head(hyps)));
  }
}

/** Kernel check computing a strictly positive-weight Farkas linear combination of existing bank inequalities. */
function xanKEvalComb(wlist, bank, bankN, acc) {
  if ((wlist === null)) {
    return cons(true, acc);
  } else if ((!pairp(wlist))) {
    return cons(null, null);
  } else {
    const p = head(wlist);
    if ((!(pairp(p) &&
      numberp(head(p)) &&
      numberp(tail(p)) &&
      (head(p) >= 0n) &&
      (head(p) < bankN) &&
      (tail(p) > 0n)))) {
      return cons(null, null);
    } else {
      const scaled = xanLinScale(bank.get(head(p)), tail(p));
      return xanKEvalComb(tail(wlist), bank, bankN, xanLinAdd(acc, scaled));
    }
  }
}

/** Check if inequality is strictly single-variable s*x_v + k <= 0 with s in {1, -1} */
function xanKExtractUnitBound(lin, expectedV) {
  const cs = tail(lin);
  if ((pairp(cs) && (tail(cs) === null) && (head(head(cs)) === expectedV))) {
    const s = tail(head(cs));
    if (((s === 1n) || (s === -1n))) {
      return cons(s, head(lin));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Zero-trust kernel step replayer verifying comb, div, mccormick, mul-const, mul-sq, fdiv/fmod, poly-eq, and teq-le deductions. */
function xanKReplayCg(steps, bank, bankN, hypsLe, hypsTeq, terms, depth) {
  if ((steps === null)) {
    return cons(true, cons(bankN, bank));
  } else if ((!pairp(steps))) {
    return cons(null, null);
  } else {
    const st = head(steps);
    const tag = ((pairp(st) && al_truthy(xanProperListP(st))) ? head(st) : null);
    if ((al_eq(tag, sym("comb")) &&
      (xanProperListLen(st) === 2n) &&
      pairp(head(tail(st))) &&
      al_truthy(xanProperListP(head(tail(st)))))) {
      const cr = xanKEvalComb(head(tail(st)), bank, bankN, xanLinConst(0n));
      if ((head(cr) === null)) {
        return cons(null, null);
      } else {
        return xanKReplayCg(tail(steps), mapPut(bank, bankN, tail(cr)), al_wrap((bankN + 1n)), hypsLe, hypsTeq, terms, depth);
      }
    } else if ((al_eq(tag, sym("div")) && (xanProperListLen(st) === 3n))) {
      const idx = nth(1n, st);
      const d = nth(2n, st);
      if ((!(numberp(idx) && numberp(d) && (idx >= 0n) && (idx < bankN) && (d > 0n)))) {
        return cons(null, null);
      } else {
        const res = xanLinCgDiv(bank.get(idx), d);
        if ((res === null)) {
          return cons(null, null);
        } else {
          return xanKReplayCg(tail(steps), mapPut(bank, bankN, res), al_wrap((bankN + 1n)), hypsLe, hypsTeq, terms, depth);
        }
      }
    } else if ((al_eq(tag, sym("mccormick")) && (xanProperListLen(st) === 4n))) {
      const mv = nth(1n, st);
      const i1 = nth(2n, st);
      const i2 = nth(3n, st);
      if ((!(numberp(mv) &&
        terms.has(mv) &&
        numberp(i1) &&
        numberp(i2) &&
        (i1 >= 0n) &&
        (i1 < bankN) &&
        (i2 >= 0n) &&
        (i2 < bankN)))) {
        return cons(null, null);
      } else {
        const td = terms.get(mv);
        if ((!(al_eq(al_at(td, 0n), sym("mul"))))) {
          return cons(null, null);
        } else {
          const va = al_at(td, 1n);
          const vb = al_at(td, 2n);
          if ((!(al_truthy(xanTermIsIntP(va, terms)) && al_truthy(xanTermIsIntP(vb, terms))))) {
            return cons(null, null);
          } else {
            const b1 = xanKExtractUnitBound(bank.get(i1), va);
            const b2 = xanKExtractUnitBound(bank.get(i2), vb);
            if (((b1 === null) || (b2 === null))) {
              return cons(null, null);
            } else {
              const s1 = head(b1);
              const k1 = tail(b1);
              const s2 = head(b2);
              const k2 = tail(b2);
              const l0 = xanLinConst((0n - (k1 * k2)));
              const l1 = xanLinAdd(l0, xanLinVarC(mv, (0n - (s1 * s2))));
              const l2 = xanLinAdd(l1, xanLinVarC(va, (0n - (s1 * k2))));
              const l3 = xanLinAdd(l2, xanLinVarC(vb, (0n - (s2 * k1))));
              return xanKReplayCg(tail(steps), mapPut(bank, bankN, l3), al_wrap((bankN + 1n)), hypsLe, hypsTeq, terms, depth);
            }
          }
        }
      }
    } else if ((al_eq(tag, sym("mul-const")) && (xanProperListLen(st) === 6n))) {
      const mv = nth(1n, st);
      const wa = nth(2n, st);
      const i1 = nth(3n, st);
      const i2 = nth(4n, st);
      const side = nth(5n, st);
      if ((!(numberp(mv) &&
        terms.has(mv) &&
        numberp(wa) &&
        ((wa === 0n) || (wa === 1n)) &&
        numberp(side) &&
        ((side === 1n) || (side === -1n)) &&
        numberp(i1) &&
        numberp(i2) &&
        (i1 >= 0n) &&
        (i1 < bankN) &&
        (i2 >= 0n) &&
        (i2 < bankN)))) {
        return cons(null, null);
      } else {
        const td = terms.get(mv);
        if ((!(al_eq(al_at(td, 0n), sym("mul"))))) {
          return cons(null, null);
        } else {
          const va = al_at(td, 1n);
          const vb = al_at(td, 2n);
          if ((!(al_truthy(xanTermIsIntP(va, terms)) && al_truthy(xanTermIsIntP(vb, terms))))) {
            return cons(null, null);
          } else {
            const vc = ((wa === 0n) ? va : vb);
            const vo = ((wa === 0n) ? vb : va);
            const b1 = xanKExtractUnitBound(bank.get(i1), vc);
            const b2 = xanKExtractUnitBound(bank.get(i2), vc);
            if (((!(b1 === null)) &&
              (!(b2 === null)) &&
              (head(b1) === 1n) &&
              (head(b2) === -1n) &&
              ((tail(b1) + tail(b2)) === 0n))) {
              const c = tail(b2);
              const eqLin = xanLinSub(xanLinVar(mv), xanLinVarC(vo, c));
              const res = ((side === 1n) ? eqLin : xanLinNeg(eqLin));
              return xanKReplayCg(tail(steps), mapPut(bank, bankN, res), al_wrap((bankN + 1n)), hypsLe, hypsTeq, terms, depth);
            } else {
              return cons(null, null);
            }
          }
        }
      }
    } else if ((al_eq(tag, sym("mul-sq")) && (xanProperListLen(st) === 2n))) {
      const mv = nth(1n, st);
      if ((!(numberp(mv) && terms.has(mv)))) {
        return cons(null, null);
      } else {
        const td = terms.get(mv);
        if ((al_eq(al_at(td, 0n), sym("mul")) &&
          (al_at(td, 1n) === al_at(td, 2n)) &&
          al_truthy(xanTermIsIntP(al_at(td, 1n), terms)))) {
          return xanKReplayCg(tail(steps), mapPut(bank, bankN, xanLinVarC(mv, -1n)), al_wrap((bankN + 1n)), hypsLe, hypsTeq, terms, depth);
        } else {
          return cons(null, null);
        }
      }
    } else if ((al_eq(tag, sym("fdiv-c")) && (xanProperListLen(st) === 3n))) {
      const qv = nth(1n, st);
      const w = nth(2n, st);
      if ((!(numberp(qv) && terms.has(qv) && numberp(w) && ((w === 1n) || (w === 2n))))) {
        return cons(null, null);
      } else {
        const td = terms.get(qv);
        if ((!(al_eq(al_at(td, 0n), sym("fdiv-c"))))) {
          return cons(null, null);
        } else {
          const va = al_at(td, 1n);
          const d = al_at(td, 2n);
          if (((!(al_truthy(xanTermIsIntP(va, terms)))) || (!numberp(d)) || (d === 0n))) {
            return cons(null, null);
          } else {
            const res = ((d > 0n) ? (
              (w === 1n)
                ? xanLinSub(xanLinVarC(qv, d), xanLinVar(va))
                : xanLinAdd(xanLinSub(xanLinVar(va), xanLinVarC(qv, d)), xanLinConst((1n - d)))
            ) : ((w === 1n) ? xanLinSub(xanLinVar(va), xanLinVarC(qv, d)) : xanLinAdd(xanLinSub(xanLinVarC(qv, d), xanLinVar(va)), xanLinConst((d + 1n)))));
            return xanKReplayCg(tail(steps), mapPut(bank, bankN, res), al_wrap((bankN + 1n)), hypsLe, hypsTeq, terms, depth);
          }
        }
      }
    } else if ((al_eq(tag, sym("fmod-c")) && (xanProperListLen(st) === 4n))) {
      const rv = nth(1n, st);
      const qv = nth(2n, st);
      const w = nth(3n, st);
      if ((!(numberp(rv) &&
        numberp(qv) &&
        terms.has(rv) &&
        terms.has(qv) &&
        numberp(w) &&
        (w >= 1n) &&
        (w <= 4n)))) {
        return cons(null, null);
      } else {
        const tr = terms.get(rv);
        const tq = terms.get(qv);
        if ((!(al_eq(al_at(tr, 0n), sym("fmod-c")) &&
          al_eq(al_at(tq, 0n), sym("fdiv-c")) &&
          (al_at(tr, 1n) === al_at(tq, 1n)) &&
          al_truthy(xanTermIsIntP(al_at(tr, 1n), terms)) &&
          numberp(al_at(tr, 2n)) &&
          numberp(al_at(tq, 2n)) &&
          (al_at(tr, 2n) === al_at(tq, 2n)) &&
          (!(al_at(tr, 2n) === 0n))))) {
          return cons(null, null);
        } else {
          const va = al_at(tr, 1n);
          const d = al_at(tr, 2n);
          const res = ((w === 1n) ? xanLinAdd(xanLinSub(xanLinVar(rv), xanLinVar(va)), xanLinVarC(qv, d)) : ((w === 2n) ? xanLinSub(xanLinSub(xanLinVar(va), xanLinVar(rv)), xanLinVarC(qv, d)) : ((w === 3n) ? ((d > 0n) ? xanLinVarC(rv, -1n) : xanLinVar(rv)) : (
            (d > 0n)
              ? xanLinAdd(xanLinVar(rv), xanLinConst((1n - d)))
              : xanLinAdd(xanLinVarC(rv, -1n), xanLinConst((d + 1n)))
          ))));
          return xanKReplayCg(tail(steps), mapPut(bank, bankN, res), al_wrap((bankN + 1n)), hypsLe, hypsTeq, terms, depth);
        }
      }
    } else if ((al_eq(tag, sym("fdiv-var")) && (xanProperListLen(st) === 6n))) {
      const qv = nth(1n, st);
      const rv = nth(2n, st);
      const pv = nth(3n, st);
      const isign = nth(4n, st);
      const w = nth(5n, st);
      if ((!(numberp(qv) &&
        numberp(rv) &&
        numberp(pv) &&
        terms.has(qv) &&
        terms.has(rv) &&
        terms.has(pv) &&
        numberp(isign) &&
        (isign >= 0n) &&
        (isign < bankN) &&
        numberp(w) &&
        (w >= 1n) &&
        (w <= 4n)))) {
        return cons(null, null);
      } else {
        const tq = terms.get(qv);
        const tr = terms.get(rv);
        const tp = terms.get(pv);
        if ((!(al_eq(al_at(tq, 0n), sym("fdiv")) &&
          al_eq(al_at(tr, 0n), sym("fmod")) &&
          al_eq(al_at(tp, 0n), sym("mul")) &&
          (al_at(tq, 1n) === al_at(tr, 1n)) &&
          (al_at(tq, 2n) === al_at(tr, 2n)) &&
          (al_at(tp, 1n) === qv) &&
          (al_at(tp, 2n) === al_at(tq, 2n)) &&
          al_truthy(xanTermIsIntP(al_at(tq, 1n), terms)) &&
          al_truthy(xanTermIsIntP(al_at(tq, 2n), terms))))) {
          return cons(null, null);
        } else {
          const va = al_at(tq, 1n);
          const vd = al_at(tq, 2n);
          const sb = xanKExtractUnitBound(bank.get(isign), vd);
          const isPos = (al_bool((!(sb === null))) && (al_bool((head(sb) === -1n)) && al_bool((tail(sb) >= 1n))));
          const isNeg = (al_bool((!(sb === null))) && (al_bool((head(sb) === 1n)) && al_bool((tail(sb) >= 1n))));
          if ((!(al_truthy(isPos) || al_truthy(isNeg)))) {
            return cons(null, null);
          } else {
            const res = ((w === 1n) ? xanLinSub(xanLinAdd(xanLinVar(pv), xanLinVar(rv)), xanLinVar(va)) : ((w === 2n) ? xanLinSub(xanLinVar(va), xanLinAdd(xanLinVar(pv), xanLinVar(rv))) : ((w === 3n) ? (al_truthy(isPos) ? xanLinVarC(rv, -1n) : xanLinVar(rv)) : (
              al_truthy(isPos)
                ? xanLinAdd(xanLinSub(xanLinVar(rv), xanLinVar(vd)), xanLinConst(1n))
                : xanLinAdd(xanLinSub(xanLinVar(vd), xanLinVar(rv)), xanLinConst(1n))
            ))));
            return xanKReplayCg(tail(steps), mapPut(bank, bankN, res), al_wrap((bankN + 1n)), hypsLe, hypsTeq, terms, depth);
          }
        }
      }
    } else if ((al_eq(tag, sym("poly-eq")) && (xanProperListLen(st) === 5n))) {
      const v1 = nth(1n, st);
      const v2 = nth(2n, st);
      const dsteps = nth(3n, st);
      const side = nth(4n, st);
      if ((numberp(side) &&
        ((side === 1n) || (side === -1n)) &&
        al_truthy(xanProperListP(dsteps)) &&
        al_truthy(xanKCheckPolyDefEq(bank, bankN, terms, v1, v2, dsteps)))) {
        const res = (
          (side === 1n)
            ? xanLinSub(xanLinVar(v1), xanLinVar(v2))
            : xanLinSub(xanLinVar(v2), xanLinVar(v1))
        );
        return xanKReplayCg(tail(steps), mapPut(bank, bankN, res), al_wrap((bankN + 1n)), hypsLe, hypsTeq, terms, depth);
      } else {
        return cons(null, null);
      }
    } else if ((al_eq(tag, sym("teq-le")) && (xanProperListLen(st) === 5n))) {
      const v1 = nth(1n, st);
      const v2 = nth(2n, st);
      const epf = nth(3n, st);
      const side = nth(4n, st);
      if ((numberp(side) &&
        ((side === 1n) || (side === -1n)) &&
        al_truthy(xanTermIsIntP(v1, terms)) &&
        al_truthy(xanTermIsIntP(v2, terms)) &&
        al_truthy(xanKCheckTeq(hypsLe, hypsTeq, terms, epf, v1, v2, al_wrap((depth + 1n)))))) {
        const res = (
          (side === 1n)
            ? xanLinSub(xanLinVar(v1), xanLinVar(v2))
            : xanLinSub(xanLinVar(v2), xanLinVar(v1))
        );
        return xanKReplayCg(tail(steps), mapPut(bank, bankN, res), al_wrap((bankN + 1n)), hypsLe, hypsTeq, terms, depth);
      } else {
        return cons(null, null);
      }
    } else {
      return cons(null, null);
    }
  }
}

/** Index the immutable hypothesis list directly for the sparse, no-derivation proof path. */
// local
/** @param {readonly unknown[]} hyps @param {bigint} idx @returns {unknown} */
function xanKHypAt(hyps, idx) {
  if ((hyps === null)) {
    return null;
  } else if ((idx === 0n)) {
    return head(hyps);
  } else {
    return xanKHypAt(tail(hyps), al_wrap((idx - 1n)));
  }
}

/** Replay a single combination using the same positive integral weights and exact linear arithmetic as the bank. */
// local
/** @param {readonly unknown[]} weights @param {readonly unknown[]} hyps @param {bigint} n @returns {[boolean, unknown]} */
function xanKCombHyps(weights, hyps, n, acc) {
  if ((weights === null)) {
    return cons(true, acc);
  } else {
    const p = head(weights);
    if ((!(pairp(p) &&
      numberp(head(p)) &&
      numberp(tail(p)) &&
      (head(p) >= 0n) &&
      (head(p) < n) &&
      (tail(p) > 0n)))) {
      return cons(null, null);
    } else {
      const scaled = xanLinScale(xanKHypAt(hyps, head(p)), tail(p));
      return xanKCombHyps(tail(weights), hyps, n, xanLinAdd(acc, scaled));
    }
  }
}

/** Main Zero-Trust Proof Kernel Entrypoint */
function xanKCheckRefutation(hypsLe, hypsTeq, hypsTne, terms, cert, depth) {
  if (((depth > 64n) || (!pairp(cert)) || (!al_truthy(xanProperListP(cert))))) {
    return null;
  } else {
    const tag = head(cert);
    if ((al_eq(tag, sym("cg")) && (xanProperListLen(cert) === 3n))) {
      const steps = nth(1n, cert);
      const cidx = nth(2n, cert);
      if ((!(numberp(cidx) && (cidx >= 0n) && al_truthy(xanProperListP(steps))))) {
        return null;
      } else if ((steps === null)) {
        return ((cidx < xanProperListLen(hypsLe)) ? xanLinIsContraP(xanKHypAt(hypsLe, cidx)) : null);
      } else if (((tail(steps) === null) &&
        pairp(head(steps)) &&
        al_eq(caar(steps), sym("comb")) &&
        (xanProperListLen(head(steps)) === 2n) &&
        (cidx === xanProperListLen(hypsLe)))) {
        const weights = head(tail(head(steps)));
        return (
          pairp(weights)
            ? (
              al_truthy(xanProperListP(weights))
                ? (() => {
                  const r = xanKCombHyps(weights, hypsLe, cidx, xanLinConst(0n));
                  return (al_truthy(head(r)) ? xanLinIsContraP(tail(r)) : null);
                })()
                : null
            )
            : null
        );
      } else {
        const loaded = xanKLoadBank(hypsLe, 0n, new Map());
        const rr = xanKReplayCg(steps, tail(loaded), head(loaded), hypsLe, hypsTeq, terms, depth);
        return (
          al_truthy(head(rr))
            ? ((cidx < head(tail(rr))) ? xanLinIsContraP(tail(tail(rr)).get(cidx)) : null)
            : null
        );
      }
    } else if ((al_eq(tag, sym("split")) && (xanProperListLen(cert) === 5n))) {
      const lexpr = nth(1n, cert);
      const k = nth(2n, cert);
      const lcert = nth(3n, cert);
      const rcert = nth(4n, cert);
      if ((!(al_truthy(xanLinValidP(lexpr, terms)) && numberp(k)))) {
        return null;
      } else {
        const leftLe = xanLinAdd(lexpr, xanLinConst((0n - k)));
        const rightLe = xanLinAdd(xanLinNeg(lexpr), xanLinConst((k + 1n)));
        return (
          al_truthy(xanKCheckRefutation(cons(leftLe, hypsLe), hypsTeq, hypsTne, terms, lcert, al_wrap((depth + 1n))))
            ? xanKCheckRefutation(cons(rightLe, hypsLe), hypsTeq, hypsTne, terms, rcert, al_wrap((depth + 1n)))
            : null
        );
      }
    } else if ((al_eq(tag, sym("teq-contra")) && (xanProperListLen(cert) === 4n))) {
      const t1 = nth(1n, cert);
      const t2 = nth(2n, cert);
      const epf = nth(3n, cert);
      return (
        numberp(t1)
          ? (
            numberp(t2)
              ? (
                al_truthy(xanPairMemSymP(hypsTne, t1, t2))
                  ? xanKCheckTeq(hypsLe, hypsTeq, terms, epf, t1, t2, al_wrap((depth + 1n)))
                  : null
              )
              : null
          )
          : null
      );
    } else if ((al_eq(tag, sym("ctor-disjoint")) && (xanProperListLen(cert) === 4n))) {
      const t1 = nth(1n, cert);
      const t2 = nth(2n, cert);
      const epf = nth(3n, cert);
      return (
        numberp(t1)
          ? (
            numberp(t2)
              ? (
                al_truthy(xanTermsDisjointP(t1, t2, terms))
                  ? xanKCheckTeq(hypsLe, hypsTeq, terms, epf, t1, t2, al_wrap((depth + 1n)))
                  : null
              )
              : null
          )
          : null
      );
    } else {
      return null;
    }
  }
}

/** Append a directed equality-proof edge to one node's adjacency list in the CC proof graph. */
function xanSAdjAddOne(adj, a, b, pf) {
  return mapPut(adj, a, cons(cons(b, pf), adj.get(a)));
}

/** Insert a bidirectional equality proof edge (forward and sym) into the CC proof graph. */
function xanSAdjAdd(adj, a, b, pf) {
  if ((a === b)) {
    return adj;
  } else {
    return xanSAdjAddOne(xanSAdjAddOne(adj, a, b, pf), b, a, [sym("sym"), pf]);
  }
}

/** Seed the congruence-closure proof graph with all path term-equality hypotheses. */
function xanSCcInitHyps(hypsTeq, adj) {
  if ((hypsTeq === null)) {
    return adj;
  } else {
    const p = head(hypsTeq);
    return xanSCcInitHyps(tail(hypsTeq), xanSAdjAdd(adj, head(p), tail(p), [sym("hyp")]));
  }
}

/** O(1) amortized two-stack BFS shortest path from src to dst in adj -> proof or nil */
/** @param {bigint} cur @param {bigint} dst @param {XanIntUSet} visited */
function xanSCcBfsStep(edges, cur, pf, qfront, qback, dst, adj, visited) {
  if ((!(edges === null))) {
    const e = head(edges);
    const nxt = head(e);
    const epf = tail(e);
    if (visited.has(nxt)) {
      return xanSCcBfsStep(tail(edges), cur, pf, qfront, qback, dst, adj, visited);
    } else {
      const npf = (al_eq(head(pf), sym("refl")) ? epf : [sym("trans"), cur, pf, epf]);
      if ((nxt === dst)) {
        return npf;
      } else {
        return xanSCcBfsStep(tail(edges), cur, pf, qfront, cons(cons(nxt, npf), qback), dst, adj, mapPut(visited, nxt, true));
      }
    }
  } else if ((!(qfront === null))) {
    const item = head(qfront);
    const ncur = head(item);
    const npf = tail(item);
    if ((ncur === dst)) {
      return npf;
    } else {
      return xanSCcBfsStep(adj.get(ncur), ncur, npf, tail(qfront), qback, dst, adj, visited);
    }
  } else if ((!(qback === null))) {
    const nf = reverse(qback);
    const item = head(nf);
    const ncur = head(item);
    const npf = tail(item);
    if ((ncur === dst)) {
      return npf;
    } else {
      return xanSCcBfsStep(adj.get(ncur), ncur, npf, tail(nf), null, dst, adj, visited);
    }
  } else {
    return null;
  }
}

/** Query the CC proof graph for a shortest certified term-equality proof between two term IDs. */
function xanSCcFindProof(adj, src, dst) {
  if ((src === dst)) {
    return [sym("refl"), src];
  } else if (((al_len(adj) === 0n) || (adj.get(src) === null) || (adj.get(dst) === null))) {
    return null;
  } else {
    const v0 = mapPut(new Map(), src, true);
    return xanSCcBfsStep(adj.get(src), src, [sym("refl"), src], null, null, dst, adj, v0);
  }
}

/** Add struct-proj edges directly from terms table */
function xanSCcAddStructProjs(tids, terms, adj) {
  if ((tids === null)) {
    return adj;
  } else {
    const tid = head(tids);
    const td = terms.get(tid);
    if ((al_eq(al_at(td, 0n), sym("app")) &&
      pairp(al_at(td, 1n)) &&
      al_eq(head(al_at(td, 1n)), sym("sget")) &&
      (xanProperListLen(al_at(td, 2n)) === 1n))) {
      const op = tail(al_at(td, 1n));
      const sn = head(op);
      const fi = tail(op);
      const arg = head(al_at(td, 2n));
      if (terms.has(arg)) {
        const da = terms.get(arg);
        if ((al_eq(al_at(da, 0n), sym("app")) &&
          pairp(al_at(da, 1n)) &&
          al_eq(head(al_at(da, 1n)), sym("smake")) &&
          al_eq(tail(al_at(da, 1n)), sn) &&
          (fi < xanProperListLen(al_at(da, 2n))))) {
          return xanSCcAddStructProjs(tail(tids), terms, xanSAdjAdd(adj, tid, nth(fi, al_at(da, 2n)), [sym("struct-proj"), fi]));
        } else {
          return xanSCcAddStructProjs(tail(tids), terms, adj);
        }
      } else {
        return xanSCcAddStructProjs(tail(tids), terms, adj);
      }
    } else {
      return xanSCcAddStructProjs(tail(tids), terms, adj);
    }
  }
}

/** Group app terms by (op . kind), preserving deterministic first-seen tid order (never merging distinct kinds). */
function xanSCcGroupAppsLoop(tids, terms, acc, opOrder) {
  if ((tids === null)) {
    return cons(acc, opOrder);
  } else {
    const tid = head(tids);
    const td = terms.get(tid);
    if (al_eq(al_at(td, 0n), sym("app"))) {
      const key = cons(al_at(td, 1n), al_at(td, 3n));
      const old = acc.get(key);
      const ord1 = ((old === null) ? cons(key, opOrder) : opOrder);
      return xanSCcGroupAppsLoop(tail(tids), terms, mapPut(acc, key, cons(tid, old)), ord1);
    } else {
      return xanSCcGroupAppsLoop(tail(tids), terms, acc, opOrder);
    }
  }
}

/** Keep only operator buckets with at least two application terms since singleton buckets can never form a congruence pair. */
function xanSCcMultiBuckets(ks, opmap, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    const b = opmap.get(head(ks));
    if ((pairp(b) && pairp(tail(b)))) {
      return xanSCcMultiBuckets(tail(ks), opmap, cons(reverse(b), acc));
    } else {
      return xanSCcMultiBuckets(tail(ks), opmap, acc);
    }
  }
}

/** Group application term IDs by operator symbol and discard singletons to accelerate congruence-closure pair scanning. */
function xanSCcBuildBuckets(tids, terms) {
  const gr = xanSCcGroupAppsLoop(tids, terms, new Map(), null);
  return xanSCcMultiBuckets(tail(gr), head(gr), null);
}

/**
 * Congruence closure step over app terms
 * Collect CC equality proofs for every corresponding pair of arguments to derive a 'congr edge.
 */
function xanSCcArgsProofs(a1, a2, adj, acc) {
  if (((a1 === null) && (a2 === null))) {
    return cons(true, reverse(acc));
  } else if (((a1 === null) || (a2 === null))) {
    return cons(null, null);
  } else {
    const p = xanSCcFindProof(adj, head(a1), head(a2));
    if ((p === null)) {
      return cons(null, null);
    } else {
      return xanSCcArgsProofs(tail(a1), tail(a2), adj, cons(p, acc));
    }
  }
}

/** Propagate ADT constructor injectivity by adding 'ctor-inj proof edges between fields of equal constructor terms. */
function xanSCcInjFields(c1, c2, a1, a2, idx, eqC, adj, changed) {
  if (((a1 === null) || (a2 === null))) {
    return cons(adj, changed);
  } else {
    const u1 = head(a1);
    const u2 = head(a2);
    if ((xanSCcFindProof(adj, u1, u2) === null)) {
      return xanSCcInjFields(c1, c2, tail(a1), tail(a2), al_wrap((idx + 1n)), eqC, xanSAdjAdd(adj, u1, u2, [sym("ctor-inj"), c1, c2, idx, eqC]), true);
    } else {
      return xanSCcInjFields(c1, c2, tail(a1), tail(a2), al_wrap((idx + 1n)), eqC, adj, changed);
    }
  }
}

/** Check one pair of matching-operator app terms for constructor injectivity or congruence closure. */
function xanSCcPairStep(id1, d1, rest, terms, adj, changed) {
  if ((rest === null)) {
    return cons(adj, changed);
  } else {
    const id2 = head(rest);
    const d2 = terms.get(id2);
    const existing = xanSCcFindProof(adj, id1, id2);
    if ((!(existing === null))) {
      if ((pairp(al_at(d1, 1n)) && al_eq(head(al_at(d1, 1n)), sym("ctor")))) {
        const ir = xanSCcInjFields(id1, id2, al_at(d1, 2n), al_at(d2, 2n), 0n, existing, adj, changed);
        return xanSCcPairStep(id1, d1, tail(rest), terms, head(ir), tail(ir));
      } else {
        return xanSCcPairStep(id1, d1, tail(rest), terms, adj, changed);
      }
    } else {
      const ar = xanSCcArgsProofs(al_at(d1, 2n), al_at(d2, 2n), adj, null);
      if (al_truthy(head(ar))) {
        return xanSCcPairStep(id1, d1, tail(rest), terms, xanSAdjAdd(adj, id1, id2, [sym("congr"), tail(ar)]), true);
      } else {
        return xanSCcPairStep(id1, d1, tail(rest), terms, adj, changed);
      }
    }
  }
}

/** Run one pairwise congruence-discovery pass over a single operator bucket, adding newly justified equality edges to `adj`. */
function xanSCcRoundBucket(tids, terms, adj, changed) {
  if (((tids === null) || (tail(tids) === null))) {
    return cons(adj, changed);
  } else {
    const id1 = head(tids);
    const d1 = terms.get(id1);
    const pr = xanSCcPairStep(id1, d1, tail(tids), terms, adj, changed);
    return xanSCcRoundBucket(tail(tids), terms, head(pr), tail(pr));
  }
}

/** Execute one congruence-closure round across all multi-term operator buckets and report whether any equality was added. */
function xanSCcRoundBuckets(buckets, terms, adj, changed) {
  if ((buckets === null)) {
    return cons(adj, changed);
  } else {
    const br = xanSCcRoundBucket(head(buckets), terms, adj, changed);
    return xanSCcRoundBuckets(tail(buckets), terms, head(br), tail(br));
  }
}

/** Repeat bucketed congruence-closure rounds up to `rounds` iterations until a fixed point is reached. */
function xanSCcSaturateBuckets(buckets, terms, adj, rounds) {
  if (((buckets === null) || (rounds <= 0n))) {
    return adj;
  } else {
    const r = xanSCcRoundBuckets(buckets, terms, adj, null);
    if ((tail(r) === null)) {
      return head(r);
    } else {
      return xanSCcSaturateBuckets(buckets, terms, head(r), al_wrap((rounds - 1n)));
    }
  }
}

/** Iterate congruence and injectivity rounds up to a fixed cap until no new proof edges are added. */
function xanSCcSaturate(tids, terms, adj, rounds) {
  return xanSCcSaturateBuckets(xanSCcBuildBuckets(tids, terms), terms, adj, rounds);
}

/** Scan disequality hypotheses for any pair proved equal in CC, emitting a 'teq-contra certificate. */
function xanSCcCheckTne(hypsTne, adj) {
  if ((hypsTne === null)) {
    return null;
  } else {
    const p = head(hypsTne);
    const pf = xanSCcFindProof(adj, head(p), tail(p));
    if ((!(pf === null))) {
      return [sym("teq-contra"), head(p), tail(p), pf];
    } else {
      return xanSCcCheckTne(tail(hypsTne), adj);
    }
  }
}

/** Search for a CC equality proof between one term and any later semantically disjoint term. */
function xanSCcCheckDisjointInner(id1, rest, terms, adj) {
  if ((rest === null)) {
    return null;
  } else {
    const id2 = head(rest);
    if (al_truthy(xanTermsDisjointP(id1, id2, terms))) {
      const pf = xanSCcFindProof(adj, id1, id2);
      if ((!(pf === null))) {
        return [sym("ctor-disjoint"), id1, id2, pf];
      } else {
        return xanSCcCheckDisjointInner(id1, tail(rest), terms, adj);
      }
    } else {
      return xanSCcCheckDisjointInner(id1, tail(rest), terms, adj);
    }
  }
}

/** Check all pairs in a term list for disjoint-constructor/constant conflicts connected in the congruence graph. */
function xanSCcCheckDisjointList(tids, terms, adj) {
  if (((tids === null) || (tail(tids) === null))) {
    return null;
  } else {
    const r = xanSCcCheckDisjointInner(head(tids), tail(tids), terms, adj);
    if ((!(r === null))) {
      return r;
    } else {
      return xanSCcCheckDisjointList(tail(tids), terms, adj);
    }
  }
}

/** Scan all term pairs for a CC equality between distinct constructors/literals, emitting 'ctor-disjoint. */
function xanSCcCheckDisjoint(tids, terms, adj) {
  if ((al_len(adj) === 0n)) {
    return null;
  } else {
    return xanSCcCheckDisjointList(mapKeys(adj), terms, adj);
  }
}

/** Collect connected int pairs from CC to bridge into LIA */
function xanSCcCollectIntEqsInner(id1, rest, terms, adj, acc) {
  if ((rest === null)) {
    return acc;
  } else {
    const id2 = head(rest);
    if (al_truthy(xanTermIsIntP(id2, terms))) {
      const pf = xanSCcFindProof(adj, id1, id2);
      if ((!(pf === null))) {
        return xanSCcCollectIntEqsInner(id1, tail(rest), terms, adj, cons([id1, id2, pf], acc));
      } else {
        return xanSCcCollectIntEqsInner(id1, tail(rest), terms, adj, acc);
      }
    } else {
      return xanSCcCollectIntEqsInner(id1, tail(rest), terms, adj, acc);
    }
  }
}

/** Collect integer-typed term pairs made equal by congruence closure for Nelson-Oppen propagation into the LIA solver. */
function xanSCcCollectIntEqsList(tids, terms, adj, acc) {
  if (((tids === null) || (tail(tids) === null))) {
    return acc;
  } else {
    const id1 = head(tids);
    if (al_truthy(xanTermIsIntP(id1, terms))) {
      return xanSCcCollectIntEqsList(tail(tids), terms, adj, xanSCcCollectIntEqsInner(id1, tail(tids), terms, adj, acc));
    } else {
      return xanSCcCollectIntEqsList(tail(tids), terms, adj, acc);
    }
  }
}

/** Harvest all CC-proved equalities between integer-typed terms to bridge into the LIA solver. */
function xanSCcCollectIntEqs(tids, terms, adj, acc) {
  if ((al_len(adj) === 0n)) {
    return acc;
  } else {
    return xanSCcCollectIntEqsList(mapKeys(adj), terms, adj, acc);
  }
}

/**
 * Solver state: (vec bank bank-n steps-rev active step-limit)
 * Append a derived linear inequality and its kernel-checkable proof step to the solver's CG bank.
 */
function xanSEmitStep(st, step, lin) {
  const bank = al_at(st, 0n);
  const bn = al_at(st, 1n);
  const srev = al_at(st, 2n);
  const act = al_at(st, 3n);
  const lim = al_at(st, 4n);
  const nbank = mapPut(bank, bn, lin);
  return [nbank, al_wrap((bn + 1n)), cons(step, srev), cons(cons(bn, lin), act), lim];
}

/** Load inequalities in bank order, or return the first constant contradiction without building its suffix. */
// local
/** @param {readonly unknown[]} hyps @param {bigint} idx @param {XanIntAnyUMap} bank @param {readonly unknown[]} actRev */
function xanSLoadHyps(hyps, idx, bank, actRev) {
  if ((hyps === null)) {
    return cons(null, [bank, idx, null, reverse(actRev), 6000n]);
  } else {
    const h = head(hyps);
    if (al_truthy(xanLinIsContraP(h))) {
      return cons(idx, null);
    } else {
      return xanSLoadHyps(tail(hyps), al_wrap((idx + 1n)), mapPut(bank, idx, h), cons(cons(idx, h), actRev));
    }
  }
}

/** Inject CC int equalities into CG bank */
function xanSInjectCcEqs(eqs, st) {
  if ((eqs === null)) {
    return st;
  } else {
    const e = head(eqs);
    const v1 = al_at(e, 0n);
    const v2 = al_at(e, 1n);
    const pf = al_at(e, 2n);
    const st1 = xanSEmitStep(st, [sym("teq-le"), v1, v2, pf, 1n], xanLinSub(xanLinVar(v1), xanLinVar(v2)));
    const st2 = xanSEmitStep(st1, [sym("teq-le"), v1, v2, pf, -1n], xanLinSub(xanLinVar(v2), xanLinVar(v1)));
    return xanSInjectCcEqs(tail(eqs), st2);
  }
}

/**
 * Inject fdiv-c, fmod-c, mul-sq axioms for terms in terms table
 * Find the matching constant-divisor 'fdiv-c term ID paired with an 'fmod-c remainder term.
 */
function xanSFindFdivCPair(tids, terms, va, d) {
  if ((tids === null)) {
    return null;
  } else {
    const tid = head(tids);
    const td = terms.get(tid);
    if ((al_eq(al_at(td, 0n), sym("fdiv-c")) && (al_at(td, 1n) === va) && (al_at(td, 2n) === d))) {
      return tid;
    } else {
      return xanSFindFdivCPair(tail(tids), terms, va, d);
    }
  }
}

/** Emit kernel-checkable mul-sq, fdiv-c, and fmod-c defining inequalities for static nonlinear terms. */
function xanSInjectStaticNl(tids, allTids, terms, st) {
  if ((tids === null)) {
    return st;
  } else {
    const tid = head(tids);
    const td = terms.get(tid);
    const tag = al_at(td, 0n);
    if ((al_eq(tag, sym("mul")) && (al_at(td, 1n) === al_at(td, 2n)))) {
      return xanSInjectStaticNl(tail(tids), allTids, terms, xanSEmitStep(st, [sym("mul-sq"), tid], xanLinVarC(tid, -1n)));
    } else if (al_eq(tag, sym("fdiv-c"))) {
      const va = al_at(td, 1n);
      const d = al_at(td, 2n);
      if ((d === 0n)) {
        return xanSInjectStaticNl(tail(tids), allTids, terms, st);
      } else {
        const l1 = (
          (d > 0n)
            ? xanLinSub(xanLinVarC(tid, d), xanLinVar(va))
            : xanLinSub(xanLinVar(va), xanLinVarC(tid, d))
        );
        const l2 = (
          (d > 0n)
            ? xanLinAdd(xanLinSub(xanLinVar(va), xanLinVarC(tid, d)), xanLinConst((1n - d)))
            : xanLinAdd(xanLinSub(xanLinVarC(tid, d), xanLinVar(va)), xanLinConst((d + 1n)))
        );
        const st1 = xanSEmitStep(st, [sym("fdiv-c"), tid, 1n], l1);
        const st2 = xanSEmitStep(st1, [sym("fdiv-c"), tid, 2n], l2);
        return xanSInjectStaticNl(tail(tids), allTids, terms, st2);
      }
    } else if (al_eq(tag, sym("fmod-c"))) {
      const va = al_at(td, 1n);
      const d = al_at(td, 2n);
      const qv = ((d === 0n) ? null : xanSFindFdivCPair(allTids, terms, va, d));
      if ((qv === null)) {
        return xanSInjectStaticNl(tail(tids), allTids, terms, st);
      } else {
        const l1 = xanLinAdd(xanLinSub(xanLinVar(tid), xanLinVar(va)), xanLinVarC(qv, d));
        const l2 = xanLinSub(xanLinSub(xanLinVar(va), xanLinVar(tid)), xanLinVarC(qv, d));
        const l3 = ((d > 0n) ? xanLinVarC(tid, -1n) : xanLinVar(tid));
        const l4 = (
          (d > 0n)
            ? xanLinAdd(xanLinVar(tid), xanLinConst((1n - d)))
            : xanLinAdd(xanLinVarC(tid, -1n), xanLinConst((d + 1n)))
        );
        const st1 = xanSEmitStep(st, [sym("fmod-c"), tid, qv, 1n], l1);
        const st2 = xanSEmitStep(st1, [sym("fmod-c"), tid, qv, 2n], l2);
        const st3 = xanSEmitStep(st2, [sym("fmod-c"), tid, qv, 3n], l3);
        const st4 = xanSEmitStep(st3, [sym("fmod-c"), tid, qv, 4n], l4);
        return xanSInjectStaticNl(tail(tids), allTids, terms, st4);
      }
    } else {
      return xanSInjectStaticNl(tail(tids), allTids, terms, st);
    }
  }
}

/** GCD normalize active list & deduplicate/subsume identical coeff vectors (keep max c0) */
function xanSGcdNormLoop(act, bank, bn, srev, outAct) {
  if ((act === null)) {
    return [null, bank, bn, srev, reverse(outAct)];
  } else {
    const item = head(act);
    const idx = head(item);
    const lin = tail(item);
    if (al_truthy(xanLinIsContraP(lin))) {
      return [idx, bank, bn, srev, outAct];
    } else if (al_truthy(xanLinIsTautP(lin))) {
      return xanSGcdNormLoop(tail(act), bank, bn, srev, outAct);
    } else {
      const g = xanLinCoeffsGcd(tail(lin), 0n);
      if ((g > 1n)) {
        const nlin = xanLinCgDiv(lin, g);
        if (al_truthy(xanLinIsContraP(nlin))) {
          return [bn, mapPut(bank, bn, nlin), al_wrap((bn + 1n)), cons([sym("div"), idx, g], srev), outAct];
        } else if (al_truthy(xanLinIsTautP(nlin))) {
          return xanSGcdNormLoop(tail(act), bank, bn, srev, outAct);
        } else {
          return xanSGcdNormLoop(tail(act), mapPut(bank, bn, nlin), al_wrap((bn + 1n)), cons([sym("div"), idx, g], srev), cons(cons(bn, nlin), outAct));
        }
      } else {
        return xanSGcdNormLoop(tail(act), bank, bn, srev, cons(item, outAct));
      }
    }
  }
}

/**
 * Encode a unit singleton direction in one fixnum; other directions retain their exact structural keys.
 * Term IDs are nonnegative, so v and -1-v distinguish the two signs without fixnum overflow.
 */
// local
/** @param {readonly unknown[]} cs @returns {unknown} */
function xanSCsKey(cs) {
  if ((pairp(cs) && (tail(cs) === null))) {
    const p = head(cs);
    const v = head(p);
    const c = tail(p);
    if ((c === 1n)) {
      return v;
    } else if ((c === -1n)) {
      return al_wrap((-1n - v));
    } else {
      return cs;
    }
  } else {
    return cs;
  }
}

/** Look up the opposite direction using the fixnum encoding or exact coefficient negation. */
// local
function xanSCsOppositeKey(key) {
  if (numberp(key)) {
    return al_wrap((-1n - key));
  } else {
    return xanLinNegCoeffs(key, null);
  }
}

/** Deduplicate active inequalities sharing the same coefficient vector, keeping only the tightest constant term. */
/** @param {readonly unknown[]} act @param {XanAnyUMap} bestMap @param {readonly unknown[]} keyOrder */
function xanSDedupActiveLoop(act, bestMap, keyOrder) {
  if ((act === null)) {
    return cons(null, xanSDedupCollect(keyOrder, bestMap, null));
  } else {
    const item = head(act);
    const lin = tail(item);
    const key = xanSCsKey(tail(lin));
    const opp = bestMap.get(xanSCsOppositeKey(key));
    if (((!(opp === null)) && ((head(lin) + head(tail(opp))) > 0n))) {
      return cons(cons(item, opp), null);
    } else {
      const prev = bestMap.get(key);
      if ((!(prev === null))) {
        if ((head(lin) > head(tail(prev)))) {
          return xanSDedupActiveLoop(tail(act), mapPut(bestMap, key, item), keyOrder);
        } else {
          return xanSDedupActiveLoop(tail(act), bestMap, keyOrder);
        }
      } else {
        return xanSDedupActiveLoop(tail(act), mapPut(bestMap, key, item), cons(key, keyOrder));
      }
    }
  }
}

/** Materialize the deduplicated active inequality list from the best-per-direction map. */
function xanSDedupCollect(keys, bestMap, acc) {
  if ((keys === null)) {
    return acc;
  } else {
    return xanSDedupCollect(tail(keys), bestMap, cons(bestMap.get(head(keys)), acc));
  }
}

/** Returns (cons contra-idx-or-nil updated-st) */
function xanSNormAndDedup(st) {
  const nr = xanSGcdNormLoop(al_at(st, 3n), al_at(st, 0n), al_at(st, 1n), al_at(st, 2n), null);
  if ((!(al_at(nr, 0n) === null))) {
    return cons(al_at(nr, 0n), [al_at(nr, 1n), al_at(nr, 2n), al_at(nr, 3n), null, al_at(st, 4n)]);
  } else {
    const dr = xanSDedupActiveLoop(al_at(nr, 4n), new Map(), null);
    if ((!(head(dr) === null))) {
      const pair = head(dr);
      const it1 = head(pair);
      const it2 = tail(pair);
      const bn = al_at(nr, 2n);
      const cLin = xanLinConst((head(tail(it1)) + head(tail(it2))));
      const step = [sym("comb"), [cons(head(it1), 1n), cons(head(it2), 1n)]];
      const nbank = mapPut(al_at(nr, 1n), bn, cLin);
      return cons(bn, [nbank, al_wrap((bn + 1n)), cons(step, al_at(nr, 3n)), null, al_at(st, 4n)]);
    } else {
      return cons(null, [al_at(nr, 1n), al_at(nr, 2n), al_at(nr, 3n), tail(dr), al_at(st, 4n)]);
    }
  }
}

/**
 * Collect tightest unit single-var bounds from active:
 * lo-map: v -> (cons k idx) meaning -v + k <= 0 (v >= k)
 * hi-map: v -> (cons k idx) meaning  v + k <= 0 (v <= -k)
 */
/** @param {readonly unknown[]} act @param {XanIntAnyUMap} lom @param {XanIntAnyUMap} him */
function xanSCollectBounds(act, lom, him) {
  if ((act === null)) {
    return cons(lom, him);
  } else {
    const item = head(act);
    const idx = head(item);
    const lin = tail(item);
    const cs = tail(lin);
    if ((pairp(cs) && (tail(cs) === null))) {
      const v = head(head(cs));
      const s = tail(head(cs));
      const k = head(lin);
      if ((s === -1n)) {
        const old = lom.get(v);
        if (((old === null) || (k > head(old)))) {
          return xanSCollectBounds(tail(act), mapPut(lom, v, cons(k, idx)), him);
        } else {
          return xanSCollectBounds(tail(act), lom, him);
        }
      } else if ((s === 1n)) {
        const old = him.get(v);
        if (((old === null) || (k > head(old)))) {
          return xanSCollectBounds(tail(act), lom, mapPut(him, v, cons(k, idx)));
        } else {
          return xanSCollectBounds(tail(act), lom, him);
        }
      } else {
        return xanSCollectBounds(tail(act), lom, him);
      }
    } else {
      return xanSCollectBounds(tail(act), lom, him);
    }
  }
}

/**
 * Emit McCormick + mul-const + fdiv-var steps using discovered bounds
 * Emit one McCormick bilinear envelope inequality for a 'mul term from a pair of unit bounds on its factors.
 */
function xanSEmitOneMccormick(mv, va, vb, b1, s1, b2, s2, st, done) {
  if (((b1 === null) || (b2 === null))) {
    return cons(st, done);
  } else {
    const i1 = tail(b1);
    const k1 = head(b1);
    const i2 = tail(b2);
    const k2 = head(b2);
    const dk = ("mc:" + String(mv) + ":" + String(i1) + ":" + String(i2));
    if (done.has(dk)) {
      return cons(st, done);
    } else {
      const l0 = xanLinConst((0n - (k1 * k2)));
      const l1 = xanLinAdd(l0, xanLinVarC(mv, (0n - (s1 * s2))));
      const l2 = xanLinAdd(l1, xanLinVarC(va, (0n - (s1 * k2))));
      const l3 = xanLinAdd(l2, xanLinVarC(vb, (0n - (s2 * k1))));
      const st1 = xanSEmitStep(st, [sym("mccormick"), mv, i1, i2], l3);
      return cons(st1, mapPut(done, dk, true));
    }
  }
}

/** Locate the paired 'fmod remainder and 'mul quotient*divisor terms for a variable-divisor 'fdiv term. */
function xanSFindFmodAndMul(tids, terms, va, vd, qv) {
  return xanSFindFmodAndMulLoop(tids, terms, va, vd, qv, null, null);
}

/** Scan term descriptors to match 'fmod(a, d) and 'mul(q, d) for a variable floor-division term. */
function xanSFindFmodAndMulLoop(tids, terms, va, vd, qv, rv, pv) {
  if ((tids === null)) {
    return cons(rv, pv);
  } else {
    const tid = head(tids);
    const td = terms.get(tid);
    const tag = al_at(td, 0n);
    const nrv = (
      ((rv === null) && al_eq(tag, sym("fmod")) && (al_at(td, 1n) === va) && (al_at(td, 2n) === vd))
        ? tid
        : rv
    );
    const npv = (
      ((pv === null) && al_eq(tag, sym("mul")) && (al_at(td, 1n) === qv) && (al_at(td, 2n) === vd))
        ? tid
        : pv
    );
    return xanSFindFmodAndMulLoop(tail(tids), terms, va, vd, qv, nrv, npv);
  }
}

/** Emit mul-const, McCormick bilinear envelopes, and variable-divisor fdiv-var axioms using discovered unit bounds. */
function xanSEnrichNl(tids, allTids, terms, lom, him, st, done) {
  if ((tids === null)) {
    return cons(st, done);
  } else {
    const tid = head(tids);
    const td = terms.get(tid);
    const tag = al_at(td, 0n);
    if (al_eq(tag, sym("mul"))) {
      const va = al_at(td, 1n);
      const vb = al_at(td, 2n);
      const loa = lom.get(va);
      const hia = him.get(va);
      const lob = lom.get(vb);
      const hib = him.get(vb);
      const r0 = (
        ((!(loa === null)) &&
          (!(hia === null)) &&
          ((head(loa) + head(hia)) === 0n) &&
          (!(done.has(("mc0:" + String(tid))))))
          ? (() => {
            const c = head(loa);
            const eqLin = xanLinSub(xanLinVar(tid), xanLinVarC(vb, c));
            const s1 = xanSEmitStep(st, [sym("mul-const"), tid, 0n, tail(hia), tail(loa), 1n], eqLin);
            const s2 = xanSEmitStep(s1, [sym("mul-const"), tid, 0n, tail(hia), tail(loa), -1n], xanLinNeg(eqLin));
            return cons(s2, mapPut(done, ("mc0:" + String(tid)), true));
          })()
          : cons(st, done)
      );
      const r1 = (
        ((!(lob === null)) &&
          (!(hib === null)) &&
          ((head(lob) + head(hib)) === 0n) &&
          (!(tail(r0).has(("mc1:" + String(tid))))))
          ? (() => {
            const c = head(lob);
            const eqLin = xanLinSub(xanLinVar(tid), xanLinVarC(va, c));
            const s1 = xanSEmitStep(head(r0), [sym("mul-const"), tid, 1n, tail(hib), tail(lob), 1n], eqLin);
            const s2 = xanSEmitStep(s1, [sym("mul-const"), tid, 1n, tail(hib), tail(lob), -1n], xanLinNeg(eqLin));
            return cons(s2, mapPut(tail(r0), ("mc1:" + String(tid)), true));
          })()
          : r0
      );
      const r2 = xanSEmitOneMccormick(tid, va, vb, loa, -1n, lob, -1n, head(r1), tail(r1));
      const r3 = xanSEmitOneMccormick(tid, va, vb, hia, 1n, hib, 1n, head(r2), tail(r2));
      const r4 = xanSEmitOneMccormick(tid, va, vb, loa, -1n, hib, 1n, head(r3), tail(r3));
      const r5 = xanSEmitOneMccormick(tid, va, vb, hia, 1n, lob, -1n, head(r4), tail(r4));
      return xanSEnrichNl(tail(tids), allTids, terms, lom, him, head(r5), tail(r5));
    } else if (al_eq(tag, sym("fdiv"))) {
      const va = al_at(td, 1n);
      const vd = al_at(td, 2n);
      const lod = lom.get(vd);
      const hid = him.get(vd);
      const isPos = (al_bool((!(lod === null))) && al_bool((head(lod) >= 1n)));
      const isNeg = (al_bool((!(hid === null))) && al_bool((head(hid) >= 1n)));
      const dk = ("fdv:" + String(tid));
      if (((al_truthy(isPos) || al_truthy(isNeg)) && (!done.has(dk)))) {
        const rp = xanSFindFmodAndMul(allTids, terms, va, vd, tid);
        const rv = head(rp);
        const pv = tail(rp);
        if (((rv === null) || (pv === null))) {
          return xanSEnrichNl(tail(tids), allTids, terms, lom, him, st, done);
        } else {
          const isign = (al_truthy(isPos) ? tail(lod) : tail(hid));
          const l1 = xanLinSub(xanLinAdd(xanLinVar(pv), xanLinVar(rv)), xanLinVar(va));
          const l2 = xanLinSub(xanLinVar(va), xanLinAdd(xanLinVar(pv), xanLinVar(rv)));
          const l3 = (al_truthy(isPos) ? xanLinVarC(rv, -1n) : xanLinVar(rv));
          const l4 = (
            al_truthy(isPos)
              ? xanLinAdd(xanLinSub(xanLinVar(rv), xanLinVar(vd)), xanLinConst(1n))
              : xanLinAdd(xanLinSub(xanLinVar(vd), xanLinVar(rv)), xanLinConst(1n))
          );
          const s1 = xanSEmitStep(st, [sym("fdiv-var"), tid, rv, pv, isign, 1n], l1);
          const s2 = xanSEmitStep(s1, [sym("fdiv-var"), tid, rv, pv, isign, 2n], l2);
          const s3 = xanSEmitStep(s2, [sym("fdiv-var"), tid, rv, pv, isign, 3n], l3);
          const s4 = xanSEmitStep(s3, [sym("fdiv-var"), tid, rv, pv, isign, 4n], l4);
          return xanSEnrichNl(tail(tids), allTids, terms, lom, him, s4, mapPut(done, dk, true));
        }
      } else {
        return xanSEnrichNl(tail(tids), allTids, terms, lom, him, st, done);
      }
    } else {
      return xanSEnrichNl(tail(tids), allTids, terms, lom, him, st, done);
    }
  }
}

/**
 * Polynomial equality shortcut over linear defs + mul terms (structural HAMT keys, zero string allocs!)
 * Collect opposite inequality pairs (l <= 0 and -l <= 0) representing exact linear equalities in the active set.
 */
function xanSFindLinDefs(act, seenMap) {
  return xanSFindEqPairs(act, new Map(), null);
}

/** Hash-match opposing active inequalities (l and -l) to identify exact equalities in O(n). */
/** @param {readonly unknown[]} act @param {XanAnyUMap} tbl @param {readonly unknown[]} eqs @returns {readonly unknown[]} */
function xanSFindEqPairs(act, tbl, eqs) {
  if ((act === null)) {
    return eqs;
  } else {
    const it = head(act);
    const lin = tail(it);
    const csKey = xanSCsKey(tail(lin));
    const oppKey = cons((0n - head(lin)), xanSCsOppositeKey(csKey));
    const hit = tbl.get(oppKey);
    if ((!(hit === null))) {
      return xanSFindEqPairs(tail(act), tbl, cons(cons(it, hit), eqs));
    } else {
      return xanSFindEqPairs(tail(act), mapPut(tbl, cons(head(lin), csKey), it), eqs);
    }
  }
}

/** Iteratively extract acyclic lin-def and mul-def polynomial definitions for the polynomial contradiction shortcut. */
function xanSBuildPolyDefs(eqPairs, mulTids, terms, pmap, dstepsRev, rounds) {
  if ((rounds <= 0n)) {
    return cons(pmap, reverse(dstepsRev));
  } else {
    const r1 = xanSPolyDefPassEqs(eqPairs, pmap, dstepsRev, null);
    const r2 = xanSPolyDefPassMuls(mulTids, terms, al_at(r1, 0n), al_at(r1, 1n), al_at(r1, 2n));
    if ((al_at(r2, 2n) === null)) {
      return cons(al_at(r2, 0n), reverse(al_at(r2, 1n)));
    } else {
      return xanSBuildPolyDefs(eqPairs, mulTids, terms, al_at(r2, 0n), al_at(r2, 1n), al_wrap((rounds - 1n)));
    }
  }
}

/** Choose an undefined variable with coefficient +1 or -1 in a linear equality to turn into a lin-def. */
function xanSFindUndefUnitVar(cs, pmap) {
  return xanSFindUndefUnitLoop(cs, pmap, null);
}

/** Pick the largest-ID undefined unit-coefficient variable in a linear equality. */
function xanSFindUndefUnitLoop(cs, pmap, best) {
  if ((cs === null)) {
    return best;
  } else {
    const p = head(cs);
    const v = head(p);
    const c = tail(p);
    if ((((c === 1n) || (c === -1n)) && (!pmap.has(v)))) {
      if (((best === null) || (v > head(best)))) {
        return xanSFindUndefUnitLoop(tail(cs), pmap, p);
      } else {
        return xanSFindUndefUnitLoop(tail(cs), pmap, best);
      }
    } else {
      return xanSFindUndefUnitLoop(tail(cs), pmap, best);
    }
  }
}

/** Run one pass recording 'lin-def polynomial definitions from discovered linear equalities. */
function xanSPolyDefPassEqs(eqs, pmap, dstepsRev, changed) {
  if ((eqs === null)) {
    return [pmap, dstepsRev, changed];
  } else {
    const ep = head(eqs);
    const it1 = head(ep);
    const it2 = tail(ep);
    const l1 = tail(it1);
    const uv = xanSFindUndefUnitVar(tail(l1), pmap);
    if ((uv === null)) {
      return xanSPolyDefPassEqs(tail(eqs), pmap, dstepsRev, changed);
    } else {
      const v = head(uv);
      const c = tail(uv);
      const posIt = ((c === 1n) ? it1 : it2);
      const negIt = ((c === 1n) ? it2 : it1);
      const pl = tail(posIt);
      const pv = xanKPolyOfLinRhs(v, head(pl), tail(pl), pmap);
      return xanSPolyDefPassEqs(tail(eqs), mapPut(pmap, v, pv), cons([sym("lin-def"), v, head(posIt), head(negIt)], dstepsRev), true);
    }
  }
}

/** Run one pass recording 'mul-def polynomial definitions for 'mul terms. */
function xanSPolyDefPassMuls(tids, terms, pmap, dstepsRev, changed) {
  if ((tids === null)) {
    return [pmap, dstepsRev, changed];
  } else {
    const v = head(tids);
    const td = terms.get(v);
    if ((al_eq(al_at(td, 0n), sym("mul")) && (!pmap.has(v)))) {
      const va = al_at(td, 1n);
      const vb = al_at(td, 2n);
      const pa = al_map_get_or(pmap, va, xanPolyVar(va));
      const pb = al_map_get_or(pmap, vb, xanPolyVar(vb));
      const pv = xanPolyMul(pa, pb);
      return xanSPolyDefPassMuls(tail(tids), terms, mapPut(pmap, v, pv), cons([sym("mul-def"), v], dstepsRev), true);
    } else {
      return xanSPolyDefPassMuls(tail(tids), terms, pmap, dstepsRev, changed);
    }
  }
}

/** Attempt to refute the active set by finding a strict inequality v1 < v2 whose polynomial normal forms are equal. */
function xanSTryPolyContra(act, allTids, terms, st) {
  const eqs = xanSFindEqPairs(act, new Map(), null);
  const pr = xanSBuildPolyDefs(eqs, allTids, terms, new Map(), null, 12n);
  const pmap = head(pr);
  const dsteps = tail(pr);
  return xanSScanPolyStrict(act, pmap, dsteps, st);
}

/** Scan active strict difference inequalities (v1 - v2 + k <= 0, k > 0) for matching polynomials and emit 'poly-eq. */
function xanSScanPolyStrict(act, pmap, dsteps, st) {
  if ((act === null)) {
    return null;
  } else {
    const it = head(act);
    const idx = head(it);
    const lin = tail(it);
    const cs = tail(lin);
    if (((head(lin) > 0n) && pairp(cs) && pairp(tail(cs)) && (tail(tail(cs)) === null))) {
      const p1 = head(cs);
      const p2 = head(tail(cs));
      const v1 = head(p1);
      const c1 = tail(p1);
      const v2 = head(p2);
      const c2 = tail(p2);
      if ((((c1 + c2) === 0n) && ((c1 === 1n) || (c1 === -1n)))) {
        const pv1 = al_map_get_or(pmap, v1, xanPolyVar(v1));
        const pv2 = al_map_get_or(pmap, v2, xanPolyVar(v2));
        if (al_equal(pv1, pv2)) {
          const side = ((c1 === 1n) ? -1n : 1n);
          const peqLin = (
            (c1 === 1n)
              ? xanLinSub(xanLinVar(v2), xanLinVar(v1))
              : xanLinSub(xanLinVar(v1), xanLinVar(v2))
          );
          const st1 = xanSEmitStep(st, [sym("poly-eq"), v1, v2, dsteps, side], peqLin);
          const peqIdx = al_wrap((al_at(st1, 1n) - 1n));
          const cLin = xanLinAdd(lin, peqLin);
          const st2 = xanSEmitStep(st1, [sym("comb"), [cons(idx, 1n), cons(peqIdx, 1n)]], cLin);
          const cIdx = al_wrap((al_at(st2, 1n) - 1n));
          return [sym("cg"), reverse(al_at(st2, 2n)), cIdx];
        } else {
          return xanSScanPolyStrict(tail(act), pmap, dsteps, st);
        }
      } else {
        return xanSScanPolyStrict(tail(act), pmap, dsteps, st);
      }
    } else {
      return xanSScanPolyStrict(tail(act), pmap, dsteps, st);
    }
  }
}

/** Collect variables used as operands OR results of mul/fdiv/fmod so unit-eq elim preserves NL structure */
function xanSCollectNlVars(tids, terms, m) {
  if ((tids === null)) {
    return m;
  } else {
    const tid = head(tids);
    const td = terms.get(tid);
    const tag = al_at(td, 0n);
    if ((al_eq(tag, sym("mul")) || al_eq(tag, sym("fdiv")) || al_eq(tag, sym("fmod")))) {
      return xanSCollectNlVars(tail(tids), terms, mapPut(mapPut(mapPut(m, tid, true), al_at(td, 1n), true), al_at(td, 2n), true));
    } else {
      return xanSCollectNlVars(tail(tids), terms, m);
    }
  }
}

/** Unit-coefficient equality substitution pass (prefers largest non-NL unit var) */
function xanSFindUnitEq(eqs, nlVars) {
  if ((eqs === null)) {
    return null;
  } else {
    const ep = head(eqs);
    const it1 = head(ep);
    const it2 = tail(ep);
    const l1 = tail(it1);
    const uv = xanSPickUnitVar(tail(l1), nlVars, null);
    if ((!(uv === null))) {
      return [head(uv), tail(uv), it1, it2];
    } else {
      return xanSFindUnitEq(tail(eqs), nlVars);
    }
  }
}

/** Select the largest-ID non-NL variable with coefficient +/-1 for Gaussian unit-equality elimination. */
function xanSPickUnitVar(cs, nlVars, best) {
  if ((cs === null)) {
    return best;
  } else {
    const p = head(cs);
    if ((((tail(p) === 1n) || (tail(p) === -1n)) && (!nlVars.has(head(p))))) {
      if (((best === null) || (head(p) > head(best)))) {
        return xanSPickUnitVar(tail(cs), nlVars, p);
      } else {
        return xanSPickUnitVar(tail(cs), nlVars, best);
      }
    } else {
      return xanSPickUnitVar(tail(cs), nlVars, best);
    }
  }
}

/** Substitute a unit equality across all other active inequalities using certified positive-weight 'comb steps. */
function xanSSubstVarLoop(act, v, posIdx, posLin, negIdx, negLin, bank, bn, srev, outAct) {
  if ((act === null)) {
    return [null, bank, bn, srev, reverse(outAct)];
  } else {
    const it = head(act);
    const idx = head(it);
    const lin = tail(it);
    if (((idx === posIdx) || (idx === negIdx))) {
      return xanSSubstVarLoop(tail(act), v, posIdx, posLin, negIdx, negLin, bank, bn, srev, outAct);
    } else {
      const c = xanLinCoeff(tail(lin), v);
      if ((c === 0n)) {
        return xanSSubstVarLoop(tail(act), v, posIdx, posLin, negIdx, negLin, bank, bn, srev, cons(it, outAct));
      } else {
        const useIdx = ((c > 0n) ? negIdx : posIdx);
        const useLin = ((c > 0n) ? negLin : posLin);
        const w = xanAbs(c);
        const nlin = xanLinAdd(lin, xanLinScale(useLin, w));
        const step = [sym("comb"), [cons(idx, 1n), cons(useIdx, w)]];
        if (al_truthy(xanLinIsContraP(nlin))) {
          return [bn, mapPut(bank, bn, nlin), al_wrap((bn + 1n)), cons(step, srev), outAct];
        } else if (al_truthy(xanLinIsTautP(nlin))) {
          return xanSSubstVarLoop(tail(act), v, posIdx, posLin, negIdx, negLin, bank, bn, srev, outAct);
        } else {
          return xanSSubstVarLoop(tail(act), v, posIdx, posLin, negIdx, negLin, mapPut(bank, bn, nlin), al_wrap((bn + 1n)), cons(step, srev), cons(cons(bn, nlin), outAct));
        }
      }
    }
  }
}

/** Returns (vec contra-idx-or-nil st eq-trace) */
function xanSElimUnitEqs(st, nlVars, eqTrace, maxIters) {
  if ((maxIters <= 0n)) {
    return [null, st, eqTrace];
  } else {
    const eqs = xanSFindEqPairs(al_at(st, 3n), new Map(), null);
    const u = xanSFindUnitEq(eqs, nlVars);
    if ((u === null)) {
      return [null, st, eqTrace];
    } else {
      const v = al_at(u, 0n);
      const c = al_at(u, 1n);
      const it1 = al_at(u, 2n);
      const it2 = al_at(u, 3n);
      const posIt = ((c === 1n) ? it1 : it2);
      const negIt = ((c === 1n) ? it2 : it1);
      const sr = xanSSubstVarLoop(al_at(st, 3n), v, head(posIt), tail(posIt), head(negIt), tail(negIt), al_at(st, 0n), al_at(st, 1n), al_at(st, 2n), null);
      if ((!(al_at(sr, 0n) === null))) {
        return [al_at(sr, 0n), [al_at(sr, 1n), al_at(sr, 2n), al_at(sr, 3n), null, al_at(st, 4n)], eqTrace];
      } else {
        const st1 = [al_at(sr, 1n), al_at(sr, 2n), al_at(sr, 3n), al_at(sr, 4n), al_at(st, 4n)];
        const nr = xanSNormAndDedup(st1);
        if ((!(head(nr) === null))) {
          return [head(nr), tail(nr), eqTrace];
        } else {
          return xanSElimUnitEqs(tail(nr), nlVars, cons([v, [posIt], [negIt]], eqTrace), al_wrap((maxIters - 1n)));
        }
      }
    }
  }
}

/** Fourier-Motzkin variable selection (minimum fill-in |pos|*|neg|) with linear !map counters */
/** @param {readonly unknown[]} act @param {readonly unknown[]} cs @param {XanIntCntUMap} pcnt @param {XanIntCntUMap} ncnt @param {XanIntList} vlist @param {XanIntUSet} seen */
function xanSCountSignsFused(act, cs, pcnt, ncnt, vlist, seen) {
  if ((!(cs === null))) {
    const p = head(cs);
    const v = head(p);
    const c = tail(p);
    const isNew = al_bool((!seen.has(v)));
    const vlist1 = (al_truthy(isNew) ? cons(v, vlist) : vlist);
    const seen1 = (al_truthy(isNew) ? mapPut(seen, v, true) : seen);
    const oldP = ((c > 0n) ? al_map_get_or(pcnt, v, 0n) : 0n);
    const pcnt1 = ((c > 0n) ? mapPut(pcnt, v, al_wrap((oldP + 1n))) : pcnt);
    const oldN = ((c < 0n) ? al_map_get_or(ncnt, v, 0n) : 0n);
    const ncnt1 = ((c < 0n) ? mapPut(ncnt, v, al_wrap((oldN + 1n))) : ncnt);
    return xanSCountSignsFused(act, tail(cs), pcnt1, ncnt1, vlist1, seen1);
  } else if ((!(act === null))) {
    return xanSCountSignsFused(tail(act), tail(tail(head(act))), pcnt, ncnt, vlist, seen);
  } else {
    return xanSPickBestVar(vlist, pcnt, ncnt, null, 0n);
  }
}

/** Select the next Fourier-Motzkin elimination variable minimizing |pos| * |neg| fill-in. */
/** @param {XanIntList} vlist @param {ReadonlyMap<bigint, bigint>} pcnt @param {ReadonlyMap<bigint, bigint>} ncnt */
function xanSPickBestVar(vlist, pcnt, ncnt, bestV, bestScore) {
  if ((vlist === null)) {
    return bestV;
  } else {
    const v = head(vlist);
    const pc = al_map_get_or(pcnt, v, 0n);
    const nc = al_map_get_or(ncnt, v, 0n);
    const sc = (pc * nc);
    if (((bestV === null) || (sc < bestScore))) {
      return xanSPickBestVar(tail(vlist), pcnt, ncnt, v, sc);
    } else {
      return xanSPickBestVar(tail(vlist), pcnt, ncnt, bestV, bestScore);
    }
  }
}

/** Partition active inequalities into positive-, negative-, and zero-coefficient buckets for a chosen variable. */
function xanSPartByVar(act, v, pos, neg, zero) {
  if ((act === null)) {
    return [reverse(pos), reverse(neg), reverse(zero)];
  } else {
    const it = head(act);
    const c = xanLinCoeff(tail(tail(it)), v);
    if ((c > 0n)) {
      return xanSPartByVar(tail(act), v, cons(it, pos), neg, zero);
    } else if ((c < 0n)) {
      return xanSPartByVar(tail(act), v, pos, cons(it, neg), zero);
    } else {
      return xanSPartByVar(tail(act), v, pos, neg, cons(it, zero));
    }
  }
}

/** Eliminate one variable between a single positive inequality and all negative inequalities via GCD-scaled 'comb steps. */
function xanSFmCrossInner(ip, lp, a, negs, v, bank, bn, srev, outAct, lim) {
  if ((negs === null)) {
    return [null, bank, bn, srev, outAct];
  } else if ((bn >= lim)) {
    return [sym("budget"), bank, bn, srev, outAct];
  } else {
    const nit = head(negs);
    const in_ = head(nit);
    const ln = tail(nit);
    const b = (0n - xanLinCoeff(tail(ln), v));
    const g = xanGcd(a, b);
    const wp = al_div(b, g);
    const wq = al_div(a, g);
    const nlin = xanLinAdd(xanLinScale(lp, wp), xanLinScale(ln, wq));
    const step = [sym("comb"), [cons(ip, wp), cons(in_, wq)]];
    if (al_truthy(xanLinIsContraP(nlin))) {
      return [bn, mapPut(bank, bn, nlin), al_wrap((bn + 1n)), cons(step, srev), outAct];
    } else if (al_truthy(xanLinIsTautP(nlin))) {
      return xanSFmCrossInner(ip, lp, a, tail(negs), v, bank, bn, srev, outAct, lim);
    } else {
      return xanSFmCrossInner(ip, lp, a, tail(negs), v, mapPut(bank, bn, nlin), al_wrap((bn + 1n)), cons(step, srev), cons(cons(bn, nlin), outAct), lim);
    }
  }
}

/** Compute all pairwise Fourier-Motzkin cross-combinations for one variable elimination step within the budget. */
function xanSFmCross(pos, negs, v, bank, bn, srev, outAct, lim) {
  if ((pos === null)) {
    return [null, bank, bn, srev, outAct];
  } else {
    const pit = head(pos);
    const ip = head(pit);
    const lp = tail(pit);
    const a = xanLinCoeff(tail(lp), v);
    const ir = xanSFmCrossInner(ip, lp, a, negs, v, bank, bn, srev, outAct, lim);
    if ((!(al_at(ir, 0n) === null))) {
      return ir;
    } else {
      return xanSFmCross(tail(pos), negs, v, al_at(ir, 1n), al_at(ir, 2n), al_at(ir, 3n), al_at(ir, 4n), lim);
    }
  }
}

/** FM loop -> (vec status contra-idx-or-nil st trace) where status in 'contra | 'sat | 'budget */
function xanSFmLoop(st, trace) {
  const act = al_at(st, 3n);
  if ((act === null)) {
    return [sym("sat"), null, st, trace];
  } else if ((al_at(st, 1n) >= al_at(st, 4n))) {
    return [sym("budget"), null, st, trace];
  } else {
    const v = xanSCountSignsFused(act, null, new Map(), new Map(), null, new Map());
    if ((v === null)) {
      return [sym("sat"), null, st, trace];
    } else {
      const pv = xanSPartByVar(act, v, null, null, null);
      const pos = al_at(pv, 0n);
      const neg = al_at(pv, 1n);
      const zero = al_at(pv, 2n);
      const ntrace = cons([v, pos, neg], trace);
      if (((pos === null) || (neg === null))) {
        return xanSFmLoop([al_at(st, 0n), al_at(st, 1n), al_at(st, 2n), zero, al_at(st, 4n)], ntrace);
      } else if ((xanProperListLen(zero) > 350n)) {
        return [sym("budget"), null, st, trace];
      } else {
        const cr = xanSFmCross(pos, neg, v, al_at(st, 0n), al_at(st, 1n), al_at(st, 2n), zero, al_at(st, 4n));
        if (al_eq(al_at(cr, 0n), sym("budget"))) {
          return [sym("budget"), null, st, trace];
        } else if ((!(al_at(cr, 0n) === null))) {
          return [
            sym("contra"),
            al_at(cr, 0n),
            [al_at(cr, 1n), al_at(cr, 2n), al_at(cr, 3n), null, al_at(st, 4n)],
            ntrace
          ];
        } else {
          const st1 = [al_at(cr, 1n), al_at(cr, 2n), al_at(cr, 3n), al_at(cr, 4n), al_at(st, 4n)];
          const nr = xanSNormAndDedup(st1);
          if ((!(head(nr) === null))) {
            return [sym("contra"), head(nr), tail(nr), ntrace];
          } else {
            return xanSFmLoop(tail(nr), ntrace);
          }
        }
      }
    }
  }
}

/**
 * Exact Rational Witness Back-Substitution to Detect Integer Gaps for Branch-and-Bound
 * Rational: (cons num den) with den > 0
 */
function xanRatLeP(r1, r2) {
  return al_bool(((head(r1) * tail(r2)) <= (head(r2) * tail(r1))));
}

/** Return the larger of two exact rational numbers (treating nil as -infinity). */
function xanRatMax(r1, r2) {
  if ((r1 === null)) {
    return r2;
  } else if ((r2 === null)) {
    return r1;
  } else if (al_truthy(xanRatLeP(r1, r2))) {
    return r2;
  } else {
    return r1;
  }
}

/** Return the smaller of two exact rational numbers (treating nil as +infinity). */
function xanRatMin(r1, r2) {
  if ((r1 === null)) {
    return r2;
  } else if ((r2 === null)) {
    return r1;
  } else if (al_truthy(xanRatLeP(r1, r2))) {
    return r1;
  } else {
    return r2;
  }
}

/** Evaluate all already-assigned variables in a linear form during exact rational back-substitution. */
function xanEvalOtherVars(cs, skipV, asgn, acc) {
  if ((cs === null)) {
    return acc;
  } else {
    const p = head(cs);
    const u = head(p);
    const c = tail(p);
    if ((u === skipV)) {
      return xanEvalOtherVars(tail(cs), skipV, asgn, acc);
    } else {
      const val = al_map_get_or(asgn, u, 0n);
      return xanEvalOtherVars(tail(cs), skipV, asgn, (acc + (c * val)));
    }
  }
}

/** For c*v + rest <= 0 with c > 0 => v <= (-rest)/c */
function xanTraceUpper(pos, v, asgn, best) {
  if ((pos === null)) {
    return best;
  } else {
    const lin = tail(head(pos));
    const c = xanLinCoeff(tail(lin), v);
    const rest = (head(lin) + xanEvalOtherVars(tail(lin), v, asgn, 0n));
    const cand = cons((0n - rest), c);
    return xanTraceUpper(tail(pos), v, asgn, xanRatMin(best, cand));
  }
}

/** For (-b)*v + rest <= 0 with b > 0 => v >= rest/b */
function xanTraceLower(neg, v, asgn, best) {
  if ((neg === null)) {
    return best;
  } else {
    const lin = tail(head(neg));
    const b = (0n - xanLinCoeff(tail(lin), v));
    const rest = (head(lin) + xanEvalOtherVars(tail(lin), v, asgn, 0n));
    const cand = cons(rest, b);
    return xanTraceLower(tail(neg), v, asgn, xanRatMax(best, cand));
  }
}

/** Returns (cons 'int-sat asgn) or (cons 'gap (cons v k)) where v has fractional gap at floor(hi)=k */
function xanSBacksubInt(trace, asgn) {
  if ((trace === null)) {
    return cons(sym("int-sat"), asgn);
  } else {
    const fr = head(trace);
    const v = al_at(fr, 0n);
    const lo = xanTraceLower(al_at(fr, 2n), v, asgn, null);
    const hi = xanTraceUpper(al_at(fr, 1n), v, asgn, null);
    if (((lo === null) && (hi === null))) {
      return xanSBacksubInt(tail(trace), mapPut(asgn, v, 0n));
    } else if ((lo === null)) {
      const k = al_div(head(hi), tail(hi));
      return xanSBacksubInt(tail(trace), mapPut(asgn, v, k));
    } else if ((hi === null)) {
      const k = xanCeilDiv(head(lo), tail(lo));
      return xanSBacksubInt(tail(trace), mapPut(asgn, v, k));
    } else {
      const ilo = xanCeilDiv(head(lo), tail(lo));
      const ihi = al_div(head(hi), tail(hi));
      if ((ilo <= ihi)) {
        return xanSBacksubInt(tail(trace), mapPut(asgn, v, ilo));
      } else {
        return cons(sym("gap"), cons(v, ihi));
      }
    }
  }
}

/**
 * Single-pass classification of nonlinear terms:
 * (vec static-nl-tids dyn-nl-tids has-mul nl-vars)
 */
/** @param {XanIntList} tids @param {ReadonlyMap<bigint, unknown>} terms @param {XanIntList} snl @param {XanIntList} dnl @param {boolean} hasMul @param {XanIntUSet} nlv @returns {readonly unknown[]} */
function xanSClassifyNlLoop(tids, terms, snl, dnl, hasMul, nlv) {
  if ((tids === null)) {
    return [reverse(snl), reverse(dnl), hasMul, nlv];
  } else {
    const tid = head(tids);
    const td = terms.get(tid);
    const tag = al_at(td, 0n);
    if (al_eq(tag, sym("mul"))) {
      const a = al_at(td, 1n);
      const b = al_at(td, 2n);
      const snl1 = ((a === b) ? cons(tid, snl) : snl);
      const m1 = mapPut(nlv, tid, true);
      const m2 = mapPut(m1, a, true);
      const m3 = mapPut(m2, b, true);
      return xanSClassifyNlLoop(tail(tids), terms, snl1, cons(tid, dnl), true, m3);
    } else if (al_eq(tag, sym("fdiv"))) {
      const m1 = mapPut(nlv, tid, true);
      const m2 = mapPut(m1, al_at(td, 1n), true);
      const m3 = mapPut(m2, al_at(td, 2n), true);
      return xanSClassifyNlLoop(tail(tids), terms, snl, cons(tid, dnl), hasMul, m3);
    } else if (al_eq(tag, sym("fmod"))) {
      const m1 = mapPut(nlv, tid, true);
      const m2 = mapPut(m1, al_at(td, 1n), true);
      const m3 = mapPut(m2, al_at(td, 2n), true);
      return xanSClassifyNlLoop(tail(tids), terms, snl, dnl, hasMul, m3);
    } else if ((al_eq(tag, sym("fdiv-c")) || al_eq(tag, sym("fmod-c")))) {
      return xanSClassifyNlLoop(tail(tids), terms, cons(tid, snl), dnl, hasMul, nlv);
    } else {
      return xanSClassifyNlLoop(tail(tids), terms, snl, dnl, hasMul, nlv);
    }
  }
}

/** Scan all term IDs to classify nonlinear subterms (squares, products, divisions) for nonlinear bound-tightening lemmas. */
function xanSClassifyNl(allTids, terms) {
  return xanSClassifyNlLoop(allTids, terms, null, null, null, new Map());
}

/**
 * Certifying single-pass interval bound propagation for nonlinear terms:
 * Given active inequalities and current single-var bounds (lom/him), derive tighter
 * single-var bounds for variables (e.g. from y+z=w or q+r<=K) using exact CG comb/div steps.
 */
function xanSTryBoundComb(cs, targetV, cTarget, lom, him, accW, accLin) {
  if ((cs === null)) {
    return cons(accW, accLin);
  } else {
    const p = head(cs);
    const u = head(p);
    const cu = tail(p);
    if ((u === targetV)) {
      return xanSTryBoundComb(tail(cs), targetV, cTarget, lom, him, accW, accLin);
    } else {
      const b = ((cu > 0n) ? lom.get(u) : him.get(u));
      if ((b === null)) {
        return null;
      } else {
        const w = xanAbs(cu);
        const bIdx = tail(b);
        const bK = head(b);
        const bLin = cons(bK, [cons(u, ((cu > 0n) ? -1n : 1n))]);
        const nlin = xanLinAdd(accLin, xanLinScale(bLin, w));
        return xanSTryBoundComb(tail(cs), targetV, cTarget, lom, him, cons(cons(bIdx, w), accW), nlin);
      }
    }
  }
}

/** Try tightening each variable's lower or upper bound from one linear inequality by combining it with current bounds on the other variables and emitting proof steps. */
function xanSPropOneIneqVars(csRem, idx, lin, lom, him, st, chg) {
  if (((csRem === null) || (al_at(st, 1n) >= al_at(st, 4n)))) {
    return [lom, him, st, chg];
  } else {
    const p = head(csRem);
    const v = head(p);
    const cv = tail(p);
    const res = xanSTryBoundComb(tail(lin), v, cv, lom, him, [cons(idx, 1n)], lin);
    if ((res === null)) {
      return xanSPropOneIneqVars(tail(csRem), idx, lin, lom, him, st, chg);
    } else {
      const wlist = head(res);
      const rawLin = tail(res);
      const absCv = xanAbs(cv);
      const kFinal = ((absCv > 1n) ? xanCeilDiv(head(rawLin), absCv) : head(rawLin));
      const isLo = al_bool((cv < 0n));
      const oldB = (al_truthy(isLo) ? lom.get(v) : him.get(v));
      if (((!(oldB === null)) && (kFinal <= head(oldB)))) {
        return xanSPropOneIneqVars(tail(csRem), idx, lin, lom, him, st, chg);
      } else {
        const st1 = xanSEmitStep(st, [sym("comb"), wlist], rawLin);
        const idx1 = al_wrap((al_at(st1, 1n) - 1n));
        const st2 = (
          (absCv > 1n)
            ? xanSEmitStep(st1, [sym("div"), idx1, absCv], cons(kFinal, [cons(v, (al_truthy(isLo) ? -1n : 1n))]))
            : st1
        );
        const bIdx = al_wrap((al_at(st2, 1n) - 1n));
        const lom1 = (al_truthy(isLo) ? mapPut(lom, v, cons(kFinal, bIdx)) : lom);
        const him1 = (al_truthy(isLo) ? him : mapPut(him, v, cons(kFinal, bIdx)));
        return xanSPropOneIneqVars(tail(csRem), idx, lin, lom1, him1, st2, true);
      }
    }
  }
}

/** Sweep one bound-propagation pass over active multi-variable inequalities (skipping unit and >32-variable rows) within the step budget. */
function xanSPropBoundsPass(act, lom, him, st, chg) {
  if (((act === null) || (al_at(st, 1n) >= al_at(st, 4n)))) {
    return [lom, him, st, chg];
  } else {
    const it = head(act);
    const idx = head(it);
    const lin = tail(it);
    const cs = tail(lin);
    if (((cs === null) || (tail(cs) === null) || (xanProperListLen(cs) > 32n))) {
      return xanSPropBoundsPass(tail(act), lom, him, st, chg);
    } else {
      const r = xanSPropOneIneqVars(cs, idx, lin, lom, him, st, chg);
      return xanSPropBoundsPass(tail(act), al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_at(r, 3n));
    }
  }
}

/** Iterate alternating-direction linear bound-propagation passes up to `rounds` times until no bound tightens. */
function xanSPropBoundsRounds(act, lom, him, st, rounds) {
  if ((rounds <= 0n)) {
    return [lom, him, st];
  } else {
    const r = xanSPropBoundsPass(act, lom, him, st, null);
    if ((al_at(r, 3n) === null)) {
      return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n)];
    } else {
      return xanSPropBoundsRounds(reverse(act), al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_wrap((rounds - 1n)));
    }
  }
}

/** Top-level certifying refutation search (with B&B split depth limit & preclassified NL info) */
function xanSRefuteLiaEx(hypsLe, hypsTeq, allTids, terms, ccEqs, nlInfo, bbDepth) {
  const initial = xanSLoadHyps(hypsLe, 0n, new Map(), null);
  const c0 = head(initial);
  if ((!(c0 === null))) {
    return [sym("cg"), null, c0];
  } else {
    const st0 = tail(initial);
    const staticNl = al_at(nlInfo, 0n);
    const dynNl = al_at(nlInfo, 1n);
    const hasMul = al_at(nlInfo, 2n);
    const nlVars = al_at(nlInfo, 3n);
    const st1 = ((ccEqs === null) ? st0 : xanSInjectCcEqs(ccEqs, st0));
    const st2 = ((staticNl === null) ? st1 : xanSInjectStaticNl(staticNl, allTids, terms, st1));
    const nr0 = xanSNormAndDedup(st2);
    if ((!(head(nr0) === null))) {
      return [sym("cg"), reverse(al_at(tail(nr0), 2n)), head(nr0)];
    } else {
      const st3 = tail(nr0);
      const er0 = (
        (dynNl === null)
          ? cons(st3, new Map())
          : (() => {
            const bs0 = xanSCollectBounds(al_at(st3, 3n), new Map(), new Map());
            const pb0 = xanSPropBoundsRounds(al_at(st3, 3n), head(bs0), tail(bs0), st3, 6n);
            return xanSEnrichNl(dynNl, allTids, terms, al_at(pb0, 0n), al_at(pb0, 1n), al_at(pb0, 2n), new Map());
          })()
      );
      const nr1 = (
        (al_at(head(er0), 1n) === al_at(st3, 1n))
          ? cons(null, head(er0))
          : xanSNormAndDedup(head(er0))
      );
      if ((!(head(nr1) === null))) {
        return [sym("cg"), reverse(al_at(tail(nr1), 2n)), head(nr1)];
      } else {
        const polyHit = ((hasMul === null) ? null : xanSTryPolyContra(al_at(tail(nr1), 3n), dynNl, terms, tail(nr1)));
        if ((!(polyHit === null))) {
          return polyHit;
        } else {
          const ue = xanSElimUnitEqs(tail(nr1), nlVars, null, 40n);
          if ((!(al_at(ue, 0n) === null))) {
            return [sym("cg"), reverse(al_at(al_at(ue, 1n), 2n)), al_at(ue, 0n)];
          } else {
            const st4 = al_at(ue, 1n);
            const eqTrace = al_at(ue, 2n);
            const nr2 = (
              (dynNl === null)
                ? cons(null, st4)
                : (() => {
                  const bs1 = xanSCollectBounds(al_at(st4, 3n), new Map(), new Map());
                  const pb1 = xanSPropBoundsRounds(al_at(st4, 3n), head(bs1), tail(bs1), st4, 6n);
                  const er1 = xanSEnrichNl(dynNl, allTids, terms, al_at(pb1, 0n), al_at(pb1, 1n), al_at(pb1, 2n), tail(er0));
                  if ((al_at(head(er1), 1n) === al_at(st4, 1n))) {
                    return cons(null, head(er1));
                  } else {
                    return xanSNormAndDedup(head(er1));
                  }
                })()
            );
            if ((!(head(nr2) === null))) {
              return [sym("cg"), reverse(al_at(tail(nr2), 2n)), head(nr2)];
            } else {
              const fmr = xanSFmLoop(tail(nr2), eqTrace);
              if (al_eq(al_at(fmr, 0n), sym("contra"))) {
                return [sym("cg"), reverse(al_at(al_at(fmr, 2n), 2n)), al_at(fmr, 1n)];
              } else if ((al_eq(al_at(fmr, 0n), sym("sat")) && (bbDepth < 8n))) {
                const bsr = xanSBacksubInt(al_at(fmr, 3n), new Map());
                if (al_eq(head(bsr), sym("gap"))) {
                  const gv = head(tail(bsr));
                  const gk = tail(tail(bsr));
                  const lexpr = xanLinVar(gv);
                  const leftLe = xanLinAdd(lexpr, xanLinConst((0n - gk)));
                  const rightLe = xanLinAdd(xanLinNeg(lexpr), xanLinConst((gk + 1n)));
                  const lcert = xanSRefuteLiaEx(cons(leftLe, hypsLe), hypsTeq, allTids, terms, ccEqs, nlInfo, al_wrap((bbDepth + 1n)));
                  if ((lcert === null)) {
                    return null;
                  } else {
                    const rcert = xanSRefuteLiaEx(cons(rightLe, hypsLe), hypsTeq, allTids, terms, ccEqs, nlInfo, al_wrap((bbDepth + 1n)));
                    if ((rcert === null)) {
                      return null;
                    } else {
                      return [sym("split"), lexpr, gk, lcert, rcert];
                    }
                  }
                } else {
                  return null;
                }
              } else {
                return null;
              }
            }
          }
        }
      }
    }
  }
}

/** Run LIA refutation with on-demand nonlinear term classification before delegating to `xan-s-refute-lia-ex`. */
function xanSRefuteLia(hypsLe, hypsTeq, allTids, terms, ccEqs, bbDepth) {
  return xanSRefuteLiaEx(hypsLe, hypsTeq, allTids, terms, ccEqs, xanSClassifyNl(allTids, terms), bbDepth);
}

/**
 * Full VC Refuter: CC + Vector Read-Over-Write + LIA + Mandatory Kernel Gate
 * Build the ordered term ID list without allocating a second copy to reverse it.
 */
// local
/** @param {bigint} n @param {XanIntList} acc @returns {XanIntList} */
function xanSCollectTidsLoop(n, acc) {
  if ((n <= 0n)) {
    return acc;
  } else {
    const i = al_wrap((n - 1n));
    return xanSCollectTidsLoop(i, cons(i, acc));
  }
}

/** Find an exact opposing coefficient vector in a short hypothesis prefix. A miss still goes to full search. */
// local
/** @param {readonly unknown[]} hyps @param {bigint} idx @param {readonly unknown[]} cs @param {unknown} threshold @returns {(bigint | null)} */
function xanSQuickOpposite(hyps, idx, cs, threshold) {
  if (((hyps === null) || (idx > 32n))) {
    return null;
  } else if (((caar(hyps) > threshold) && al_equal(cdar(hyps), cs))) {
    return idx;
  } else {
    return xanSQuickOpposite(tail(hyps), al_wrap((idx + 1n)), cs, threshold);
  }
}

/**
 * Build a plain CG certificate for a constant contradiction or two exact opposing inequalities.
 * Bank indices are in input order; the unmodified kernel replays all arithmetic and checks the conclusion.
 */
// local
/** @param {readonly unknown[]} hyps @returns {unknown} */
function xanSQuickCg(hyps) {
  if ((hyps === null)) {
    return null;
  } else {
    const h = head(hyps);
    if ((tail(h) === null)) {
      if ((head(h) > 0n)) {
        return [sym("cg"), null, 0n];
      } else {
        return null;
      }
    } else if ((tail(hyps) === null)) {
      return null;
    } else {
      const idx = xanSQuickOpposite(tail(hyps), 1n, xanLinNegCoeffs(tail(h), null), (0n - head(h)));
      if ((idx === null)) {
        return null;
      } else {
        return [sym("cg"), [[sym("comb"), [cons(0n, 1n), cons(idx, 1n)]]], xanProperListLen(hyps)];
      }
    }
  }
}

/** Attempt a pure LIA refutation using precomputed nonlinear metadata and return the certificate only if the kernel checker verifies it. */
function xanSProveLiaOnlyEx(hypsLe, hypsTeq, allTids, terms, nlInfo) {
  const cert = al_or(
    xanSQuickCg(hypsLe),
    () => xanSRefuteLiaEx(hypsLe, hypsTeq, allTids, terms, null, nlInfo, 0n)
  );
  if (((!(cert === null)) && al_truthy(xanKCheckRefutation(hypsLe, hypsTeq, null, terms, cert, 0n)))) {
    return cert;
  } else {
    return null;
  }
}

/** Run the LIA refuter and immediately gate its certificate through the zero-trust kernel (for vector/NO lemmas). */
function xanSProveLiaOnly(hypsLe, hypsTeq, allTids, terms) {
  return xanSProveLiaOnlyEx(hypsLe, hypsTeq, allTids, terms, xanSClassifyNl(allTids, terms));
}

/** Locate an existing 'vlen(v) term ID in the terms table for vector read-over-write axiom instantiation. */
function xanSFindVlenId(tids, terms, v) {
  if ((tids === null)) {
    return null;
  } else {
    const tid = head(tids);
    const td = terms.get(tid);
    if ((al_eq(al_at(td, 0n), sym("app")) &&
      al_eq(al_at(td, 1n), sym("vlen")) &&
      (xanProperListLen(al_at(td, 2n)) === 1n) &&
      (head(al_at(td, 2n)) === v))) {
      return tid;
    } else {
      return xanSFindVlenId(tail(tids), terms, v);
    }
  }
}

/** Add vector read-over-write / read-over-make edges verified by LIA bounds proofs (exact int vecs only, NEVER f32vec!) */
function xanSCcAddVecAxioms(tids, allTids, hypsLe, hypsTeq, terms, adj) {
  if ((tids === null)) {
    return adj;
  } else {
    const tid = head(tids);
    const td = terms.get(tid);
    if ((al_eq(al_at(td, 0n), sym("app")) &&
      pairp(al_at(td, 1n)) &&
      al_eq(head(al_at(td, 1n)), sym("vref")) &&
      al_truthy(xanExactIntVecKindP(tail(al_at(td, 1n)))) &&
      (xanProperListLen(al_at(td, 2n)) === 2n))) {
      const vt = tail(al_at(td, 1n));
      const vs = nth(0n, al_at(td, 2n));
      const j = nth(1n, al_at(td, 2n));
      const ds = terms.get(vs);
      if ((al_eq(al_at(ds, 0n), sym("app")) &&
        pairp(al_at(ds, 1n)) &&
        al_eq(head(al_at(ds, 1n)), sym("vset")) &&
        al_eq(tail(al_at(ds, 1n)), vt) &&
        (xanProperListLen(al_at(ds, 2n)) === 3n))) {
        const v0 = nth(0n, al_at(ds, 2n));
        const i = nth(1n, al_at(ds, 2n));
        const x = nth(2n, al_at(ds, 2n));
        const vlenId = xanSFindVlenId(allTids, terms, v0);
        const eqIj = (
          (i === j)
            ? [sym("refl"), i]
            : (() => {
              const clt = xanSProveLiaOnly(cons(xanLinAdd(xanLinSub(xanLinVar(i), xanLinVar(j)), xanLinConst(1n)), hypsLe), hypsTeq, allTids, terms);
              const cgt = xanSProveLiaOnly(cons(xanLinAdd(xanLinSub(xanLinVar(j), xanLinVar(i)), xanLinConst(1n)), hypsLe), hypsTeq, allTids, terms);
              if (((!(clt === null)) && (!(cgt === null)))) {
                return [sym("lia-eq"), clt, cgt];
              } else {
                return null;
              }
            })()
        );
        if (((!(vlenId === null)) && (!(eqIj === null)))) {
          const cGe0 = xanSProveLiaOnly(cons(xanLinAdd(xanLinVar(i), xanLinConst(1n)), hypsLe), hypsTeq, allTids, terms);
          const cLt = xanSProveLiaOnly(cons(xanLinSub(xanLinVar(vlenId), xanLinVar(i)), hypsLe), hypsTeq, allTids, terms);
          if (((!(cGe0 === null)) && (!(cLt === null)))) {
            return xanSCcAddVecAxioms(tail(tids), allTids, hypsLe, hypsTeq, terms, xanSAdjAdd(adj, tid, x, [sym("vec-ref-set-same"), eqIj, vlenId, cGe0, cLt]));
          } else {
            return xanSCcAddVecAxioms(tail(tids), allTids, hypsLe, hypsTeq, terms, adj);
          }
        } else {
          return xanSCcAddVecAxioms(tail(tids), allTids, hypsLe, hypsTeq, terms, adj);
        }
      } else if ((al_eq(al_at(ds, 0n), sym("app")) &&
        pairp(al_at(ds, 1n)) &&
        al_eq(head(al_at(ds, 1n)), sym("vmake")) &&
        al_eq(tail(al_at(ds, 1n)), vt) &&
        (xanProperListLen(al_at(ds, 2n)) === 2n))) {
        const n = nth(0n, al_at(ds, 2n));
        const x = nth(1n, al_at(ds, 2n));
        const cGe0 = xanSProveLiaOnly(cons(xanLinAdd(xanLinVar(j), xanLinConst(1n)), hypsLe), hypsTeq, allTids, terms);
        const cLt = xanSProveLiaOnly(cons(xanLinSub(xanLinVar(n), xanLinVar(j)), hypsLe), hypsTeq, allTids, terms);
        if (((!(cGe0 === null)) && (!(cLt === null)))) {
          return xanSCcAddVecAxioms(tail(tids), allTids, hypsLe, hypsTeq, terms, xanSAdjAdd(adj, tid, x, [sym("vec-ref-make"), cGe0, cLt]));
        } else {
          return xanSCcAddVecAxioms(tail(tids), allTids, hypsLe, hypsTeq, terms, adj);
        }
      } else {
        return xanSCcAddVecAxioms(tail(tids), allTids, hypsLe, hypsTeq, terms, adj);
      }
    } else {
      return xanSCcAddVecAxioms(tail(tids), allTids, hypsLe, hypsTeq, terms, adj);
    }
  }
}

/**
 * Collect CC-relevant int terms (args of repeated-op app terms, hyps-tne int endpoints, or int nodes already in adj).
 * Any int term outside this set has degree 0 in adj, no tne, and no repeated-op app parent, so Nelson-Oppen LIA->CC
 * propagation on it can never trigger congr, ctor-inj, ctor-disjoint, or teq-contra.
 */
/** @param {XanIntList} args @param {ReadonlyMap<bigint, unknown>} terms @param {XanIntUSet} m @returns {XanIntUSet} */
function xanSAddIntArgs(args, terms, m) {
  if ((args === null)) {
    return m;
  } else {
    const a = head(args);
    if (al_truthy(xanTermIsIntP(a, terms))) {
      return xanSAddIntArgs(tail(args), terms, mapPut(m, a, true));
    } else {
      return xanSAddIntArgs(tail(args), terms, m);
    }
  }
}

/** Record all integer-typed argument term IDs from applications in one congruence bucket for targeted Nelson-Oppen equality probing. */
/** @param {XanIntList} tids @param {ReadonlyMap<bigint, unknown>} terms @param {XanIntUSet} m @returns {XanIntUSet} */
function xanSAddBucketIntArgs(tids, terms, m) {
  if ((tids === null)) {
    return m;
  } else {
    const td = terms.get(head(tids));
    return xanSAddBucketIntArgs(tail(tids), terms, xanSAddIntArgs(al_at(td, 2n), terms, m));
  }
}

/** Aggregate integer-typed application arguments across all multi-term congruence buckets into `m`. */
/** @param {readonly XanIntList[]} buckets @param {ReadonlyMap<bigint, unknown>} terms @param {XanIntUSet} m @returns {XanIntUSet} */
function xanSAddBucketsIntArgs(buckets, terms, m) {
  if ((buckets === null)) {
    return m;
  } else {
    return xanSAddBucketsIntArgs(tail(buckets), terms, xanSAddBucketIntArgs(head(buckets), terms, m));
  }
}

/** Record integer-typed endpoints of term-disequality hypotheses in the set of Nelson-Oppen relevant integer terms. */
/** @param {readonly [bigint, bigint][]} hypsTne @param {ReadonlyMap<bigint, unknown>} terms @param {XanIntUSet} m @returns {XanIntUSet} */
function xanSAddTneInts(hypsTne, terms, m) {
  if ((hypsTne === null)) {
    return m;
  } else {
    const p = head(hypsTne);
    const a = head(p);
    const b = tail(p);
    const m1 = (al_truthy(xanTermIsIntP(a, terms)) ? mapPut(m, a, true) : m);
    const m2 = (al_truthy(xanTermIsIntP(b, terms)) ? mapPut(m1, b, true) : m1);
    return xanSAddTneInts(tail(hypsTne), terms, m2);
  }
}

/** Record integer-typed nodes present in the congruence adjacency graph as Nelson-Oppen relevant integer terms. */
/** @param {XanIntList} ks @param {ReadonlyMap<bigint, unknown>} terms @param {XanIntUSet} m @returns {XanIntUSet} */
function xanSAddAdjInts(ks, terms, m) {
  if ((ks === null)) {
    return m;
  } else {
    const k = head(ks);
    if (al_truthy(xanTermIsIntP(k, terms))) {
      return xanSAddAdjInts(tail(ks), terms, mapPut(m, k, true));
    } else {
      return xanSAddAdjInts(tail(ks), terms, m);
    }
  }
}

/** Collect the minimal set of integer term IDs shared across congruence buckets, disequalities, and EUF edges to avoid wasteful Nelson-Oppen probing. */
/** @param {readonly XanIntList[]} buckets @param {readonly [bigint, bigint][]} hypsTne @param {ReadonlyMap<bigint, unknown>} adj @param {ReadonlyMap<bigint, unknown>} terms @returns {XanIntList} */
function xanSCcRelevantInts(buckets, hypsTne, adj, terms) {
  const m0 = xanSAddBucketsIntArgs(buckets, terms, new Map());
  const m1 = xanSAddTneInts(hypsTne, terms, m0);
  const m2 = ((al_len(adj) === 0n) ? m1 : xanSAddAdjInts(mapKeys(adj), terms, m1));
  return mapKeys(m2);
}

/**
 * Propagate LIA-proved equalities between CC-relevant int terms into CC (for congruence on app args!)
 * Returns (cons changed-p adj)
 */
function xanSCcAddLiaEqsInner(id1, rest, hypsLe, hypsTeq, allTids, terms, nlInfo, adj, chg) {
  if ((rest === null)) {
    return cons(chg, adj);
  } else {
    const id2 = head(rest);
    if ((xanSCcFindProof(adj, id1, id2) === null)) {
      const clt = xanSProveLiaOnlyEx(cons(xanLinAdd(xanLinSub(xanLinVar(id1), xanLinVar(id2)), xanLinConst(1n)), hypsLe), hypsTeq, allTids, terms, nlInfo);
      if ((clt === null)) {
        return xanSCcAddLiaEqsInner(id1, tail(rest), hypsLe, hypsTeq, allTids, terms, nlInfo, adj, chg);
      } else {
        const cgt = xanSProveLiaOnlyEx(cons(xanLinAdd(xanLinSub(xanLinVar(id2), xanLinVar(id1)), xanLinConst(1n)), hypsLe), hypsTeq, allTids, terms, nlInfo);
        if ((cgt === null)) {
          return xanSCcAddLiaEqsInner(id1, tail(rest), hypsLe, hypsTeq, allTids, terms, nlInfo, adj, chg);
        } else {
          return xanSCcAddLiaEqsInner(id1, tail(rest), hypsLe, hypsTeq, allTids, terms, nlInfo, xanSAdjAdd(adj, id1, id2, [sym("lia-eq"), clt, cgt]), true);
        }
      }
    } else {
      return xanSCcAddLiaEqsInner(id1, tail(rest), hypsLe, hypsTeq, allTids, terms, nlInfo, adj, chg);
    }
  }
}

/** Probe pairs of relevant integer terms via LIA for implied equalities and add justified `'lia-eq` edges to the EUF graph. */
function xanSCcAddLiaEqsLoop(tids, allTids, hypsLe, hypsTeq, terms, nlInfo, adj, chg) {
  if (((tids === null) || (tail(tids) === null))) {
    return cons(chg, adj);
  } else {
    const r = xanSCcAddLiaEqsInner(head(tids), tail(tids), hypsLe, hypsTeq, allTids, terms, nlInfo, adj, chg);
    return xanSCcAddLiaEqsLoop(tail(tids), allTids, hypsLe, hypsTeq, terms, nlInfo, tail(r), head(r));
  }
}

/**
 * MANDATORY KERNEL-GATED REFUTATION ENTRYPOINT
 * Returns (cons 'ok cert) | (cons 'kernel-err msg) | (cons 'unproved nil)
 */
function xanProveRefutationCore(hypsLe, hypsTeq, hypsTne, nextId, terms) {
  const allTids = xanSCollectTidsLoop(nextId, null);
  const nlInfo = xanSClassifyNl(allTids, terms);
  const buckets = xanSCcBuildBuckets(allTids, terms);
  const adj0 = xanSCcInitHyps(hypsTeq, new Map());
  const adj1 = xanSCcAddStructProjs(allTids, terms, adj0);
  const adj2 = xanSCcAddVecAxioms(allTids, allTids, hypsLe, hypsTeq, terms, adj1);
  const adj3 = xanSCcSaturateBuckets(buckets, terms, adj2, 5n);
  const ccHit = al_or(xanSCcCheckTne(hypsTne, adj3), () => xanSCcCheckDisjoint(allTids, terms, adj3));
  if ((!(ccHit === null))) {
    if (al_truthy(xanKCheckRefutation(hypsLe, hypsTeq, hypsTne, terms, ccHit, 0n))) {
      return cons(sym("ok"), ccHit);
    } else {
      return cons(sym("kernel-err"), "Internal kernel rejection on CC certificate");
    }
  } else {
    const ccEqs = xanSCcCollectIntEqs(allTids, terms, adj3, null);
    const liaCert = xanSRefuteLiaEx(hypsLe, hypsTeq, allTids, terms, ccEqs, nlInfo, 0n);
    if ((!(liaCert === null))) {
      if (al_truthy(xanKCheckRefutation(hypsLe, hypsTeq, hypsTne, terms, liaCert, 0n))) {
        return cons(sym("ok"), liaCert);
      } else {
        return cons(sym("kernel-err"), "Internal kernel rejection on LIA certificate");
      }
    } else {
      const ccInts = ((nextId > 48n) ? null : xanSCcRelevantInts(buckets, hypsTne, adj3, terms));
      if (((ccInts === null) || (tail(ccInts) === null))) {
        return cons(sym("unproved"), null);
      } else {
        const noR = xanSCcAddLiaEqsLoop(ccInts, allTids, hypsLe, hypsTeq, terms, nlInfo, adj3, null);
        if ((head(noR) === null)) {
          return cons(sym("unproved"), null);
        } else {
          const adj4 = tail(noR);
          const adj5 = xanSCcSaturateBuckets(buckets, terms, adj4, 4n);
          const ccHit2 = al_or(xanSCcCheckTne(hypsTne, adj5), () => xanSCcCheckDisjoint(allTids, terms, adj5));
          if ((!(ccHit2 === null))) {
            if (al_truthy(xanKCheckRefutation(hypsLe, hypsTeq, hypsTne, terms, ccHit2, 0n))) {
              return cons(sym("ok"), ccHit2);
            } else {
              return cons(sym("kernel-err"), "Internal kernel rejection on NO-CC certificate");
            }
          } else {
            const ccEqs2 = xanSCcCollectIntEqs(allTids, terms, adj5, null);
            const liaCert2 = (
              (ccEqs2 === null)
                ? null
                : xanSRefuteLiaEx(hypsLe, hypsTeq, allTids, terms, ccEqs2, nlInfo, 0n)
            );
            if ((liaCert2 === null)) {
              return cons(sym("unproved"), null);
            } else if (al_truthy(xanKCheckRefutation(hypsLe, hypsTeq, hypsTne, terms, liaCert2, 0n))) {
              return cons(sym("ok"), liaCert2);
            } else {
              return cons(sym("kernel-err"), "Internal kernel rejection on NO-LIA certificate");
            }
          }
        }
      }
    }
  }
}

/** Run the refutation prover in a scratch arena, avoiding graph construction for a direct CG contradiction. */
function xanProveRefutation(hypsLe, hypsTeq, hypsTne, nextId, terms) {
  {
    // with-arena
    const cert = xanSQuickCg(hypsLe);
    if ((cert === null)) {
      return xanProveRefutationCore(hypsLe, hypsTeq, hypsTne, nextId, terms);
    } else if (al_truthy(xanKCheckRefutation(hypsLe, hypsTeq, hypsTne, terms, cert, 0n))) {
      return cons(sym("ok"), cert);
    } else {
      return cons(sym("kernel-err"), "Internal kernel rejection on direct CG certificate");
    }
  }
}

/** Create the initial symbolic state with canonical boolean literal terms t (id 0), nil (id 1), and t != nil. */
function xanStInit() {
  const t0 = mapPut(mapPut(new Map(), 0n, [sym("app"), cons(sym("bool-lit"), true), null, sym("bool")]), 1n, [sym("app"), cons(sym("bool-lit"), null), null, sym("bool")]);
  const c0 = mapPut(mapPut(new Map(), "bool:t", 0n), "bool:nil", 1n);
  return [2n, t0, c0, null, null, [cons(0n, 1n)], 0n, 0n, null, null];
}

/** Return the reserved symbolic term ID (0) representing boolean true. */
function xanStTrueId() {
  return 0n;
}

/** Return the reserved symbolic term ID (1) representing boolean false/nil. */
function xanStFalseId() {
  return 1n;
}

/** Return the path's trap-event log: (vec kind term-ids) entries for runtime checks that definitely executed. */
function xanStEvs(st) {
  return al_vec_get_or(st, 8n, null);
}

/** Return the equivalence check-mode flag (non-nil: event sites must be justified by the log, never extend it). */
function xanStMode(st) {
  return al_vec_get_or(st, 9n, null);
}

/** Allocate a new uncached symbolic term ID with the given descriptor in the state. */
function xanStAllocFresh(st, desc) {
  const id = al_at(st, 0n);
  return cons(
    id,
    [
      al_wrap((id + 1n)),
      mapPut(al_at(st, 1n), id, desc),
      al_at(st, 2n),
      al_at(st, 3n),
      al_at(st, 4n),
      al_at(st, 5n),
      al_at(st, 6n),
      al_at(st, 7n),
      xanStEvs(st),
      xanStMode(st)
    ]
  );
}

/** Hash-cons a deterministic symbolic term by string key so identical expressions share one term ID. */
function xanStAllocCached(st, key, desc) {
  const tc = al_at(st, 2n);
  if (tc.has(key)) {
    return cons(tc.get(key), st);
  } else {
    const id = al_at(st, 0n);
    return cons(
      id,
      [
        al_wrap((id + 1n)),
        mapPut(al_at(st, 1n), id, desc),
        mapPut(tc, key, id),
        al_at(st, 3n),
        al_at(st, 4n),
        al_at(st, 5n),
        al_at(st, 6n),
        al_at(st, 7n),
        xanStEvs(st),
        xanStMode(st)
      ]
    );
  }
}

/** Conjoin a canonical linear inequality hypothesis (lin <= 0) onto a symbolic path state. */
function xanStAddLe(st, lin) {
  return [
    al_at(st, 0n),
    al_at(st, 1n),
    al_at(st, 2n),
    cons(lin, al_at(st, 3n)),
    al_at(st, 4n),
    al_at(st, 5n),
    al_at(st, 6n),
    al_at(st, 7n),
    xanStEvs(st),
    xanStMode(st)
  ];
}

/** Conjoin an exact integer equality (lin = 0) as both lin <= 0 and -lin <= 0. */
function xanStAddEqInt(st, lin) {
  return xanStAddLe(xanStAddLe(st, lin), xanLinNeg(lin));
}

/** Record a term equality hypothesis (t1 = t2), also adding linear equalities when both terms are integers. */
function xanStAddTeq(st, t1, t2) {
  if ((t1 === t2)) {
    return st;
  } else {
    const s1 = [
      al_at(st, 0n),
      al_at(st, 1n),
      al_at(st, 2n),
      al_at(st, 3n),
      cons(cons(t1, t2), al_at(st, 4n)),
      al_at(st, 5n),
      al_at(st, 6n),
      al_at(st, 7n),
      xanStEvs(st),
      xanStMode(st)
    ];
    const terms = al_at(s1, 1n);
    if ((al_truthy(xanTermIsIntP(t1, terms)) && al_truthy(xanTermIsIntP(t2, terms)))) {
      return xanStAddEqInt(s1, xanLinSub(xanLinVar(t1), xanLinVar(t2)));
    } else {
      return s1;
    }
  }
}

/** Record a term disequality hypothesis (t1 != t2) onto a symbolic path state. */
function xanStAddTne(st, t1, t2) {
  return [
    al_at(st, 0n),
    al_at(st, 1n),
    al_at(st, 2n),
    al_at(st, 3n),
    al_at(st, 4n),
    cons(cons(t1, t2), al_at(st, 5n)),
    al_at(st, 6n),
    al_at(st, 7n),
    xanStEvs(st),
    xanStMode(st)
  ];
}

/** Increment the state's verified VC and kernel-checked certificate counters. */
function xanStBumpVc(st, nVc, nCert) {
  return [
    al_at(st, 0n),
    al_at(st, 1n),
    al_at(st, 2n),
    al_at(st, 3n),
    al_at(st, 4n),
    al_at(st, 5n),
    al_wrap((al_at(st, 6n) + nVc)),
    al_wrap((al_at(st, 7n) + nCert)),
    xanStEvs(st),
    xanStMode(st)
  ];
}

/** Return the state with a replaced trap-event log and check-mode flag (all path facts and counters kept). */
function xanStWithEvs(st, evs, mode) {
  return [
    al_at(st, 0n),
    al_at(st, 1n),
    al_at(st, 2n),
    al_at(st, 3n),
    al_at(st, 4n),
    al_at(st, 5n),
    al_at(st, 6n),
    al_at(st, 7n),
    evs,
    mode
  ];
}

/** Intern a cached symbolic term constrained to equal a specific exact BigInt constant. */
function xanStIntConst(st, n) {
  const key = ("int:" + String(n));
  const tc = al_at(st, 2n);
  if (tc.has(key)) {
    return cons(tc.get(key), st);
  } else {
    const ar = xanStAllocCached(st, key, [sym("var"), ("__c_" + String(n)), sym("int")]);
    const id = head(ar);
    const s1 = tail(ar);
    const s2 = xanStAddEqInt(s1, xanLinAdd(xanLinVar(id), xanLinConst((0n - n))));
    return cons(id, s2);
  }
}

/** Intern a cached symbolic literal term (string, symbol, or empty list) with its semantic kind. */
function xanStLit(st, val, kind) {
  const key = ("lit:" + String(kind) + ":" + String(val));
  return xanStAllocCached(st, key, [sym("app"), cons(sym("lit"), val), null, kind]);
}

/** Conjoin lower and upper integer range hypotheses (lo <= vid <= hi) onto a symbolic state. */
function xanStAssumeRange(st, vid, lo, hi) {
  const s1 = xanStAddLe(st, xanLinAdd(xanLinVarC(vid, -1n), xanLinConst(lo)));
  const s2 = xanStAddLe(s1, xanLinAdd(xanLinVar(vid), xanLinConst((0n - hi))));
  return s2;
}

/** Intern the cached non-negative container length term vlen(vid) bounded by [0, xan-vlen-max]. */
function xanStVlen(st, vid) {
  const key = ("vlen:" + String(vid));
  const tc = al_at(st, 2n);
  if (tc.has(key)) {
    return cons(tc.get(key), st);
  } else {
    const ar = xanStAllocCached(st, key, [sym("app"), sym("vlen"), [vid], sym("int")]);
    const lid = head(ar);
    const s1 = xanStAssumeRange(tail(ar), lid, 0n, xanVlenMax());
    return cons(lid, s1);
  }
}

/** Intern the cached positive ADT structural size term sizeof(tid) >= 1 for termination proofs. */
function xanStSizeof(st, tid) {
  const key = ("sizeof:" + String(tid));
  const tc = al_at(st, 2n);
  if (tc.has(key)) {
    return cons(tc.get(key), st);
  } else {
    const ar = xanStAllocCached(st, key, [sym("app"), sym("sizeof"), [tid], sym("int")]);
    const sid = head(ar);
    const s1 = xanStAddLe(tail(ar), xanLinAdd(xanLinVarC(sid, -1n), xanLinConst(1n)));
    return cons(sid, s1);
  }
}

/** Format a list of argument term IDs into a comma-separated hash-cons key fragment. */
function xanIdsKey(ids, acc) {
  if ((ids === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xanIdsKey(tail(ids), cons(("," + String(head(ids))), acc));
  }
}

/** Intern a cached uninterpreted/interpreted application term (app op arg-ids kind) in the state, keyed by kind. */
function xanStApp(st, opKey, op, argIds, kind) {
  const key = (opKey + ":" + formatSexp(kind) + "(" + xanIdsKey(argIds, null) + ")");
  return xanStAllocCached(st, key, [sym("app"), op, argIds, kind]);
}

/**
 * Check if a state is dead (contradictory under current path hypotheses)
 * Returns (cons 'dead st-bumped) | (cons 'alive st) | (cons 'kernel-err msg)
 */
function xanStCheckDead(st) {
  const r = xanProveRefutation(al_at(st, 3n), al_at(st, 4n), al_at(st, 5n), al_at(st, 0n), al_at(st, 1n));
  if (al_eq(head(r), sym("ok"))) {
    return cons(sym("dead"), xanStBumpVc(st, 0n, 1n));
  } else if (al_eq(head(r), sym("kernel-err"))) {
    return r;
  } else {
    return cons(sym("alive"), st);
  }
}

/** Prove a single linear inequality lin <= 0 on state st (by refuting -lin + 1 <= 0, i.e., lin >= 1) */
function xanVcProveLe(st, lin, desc) {
  const negGoal = xanLinAdd(xanLinNeg(lin), xanLinConst(1n));
  const r = xanProveRefutation(cons(negGoal, al_at(st, 3n)), al_at(st, 4n), al_at(st, 5n), al_at(st, 0n), al_at(st, 1n));
  if (al_eq(head(r), sym("ok"))) {
    return cons(true, xanStBumpVc(st, 1n, 1n));
  } else if (al_eq(head(r), sym("kernel-err"))) {
    return cons(null, tail(r));
  } else {
    return xanErrCat("Verification failed: could not prove ", desc);
  }
}

/** Prove integer non-zero (v != 0) by refuting v = 0 */
function xanVcProveNz(st, vid, desc) {
  const hyps1 = cons(xanLinVar(vid), cons(xanLinVarC(vid, -1n), al_at(st, 3n)));
  const r = xanProveRefutation(hyps1, al_at(st, 4n), al_at(st, 5n), al_at(st, 0n), al_at(st, 1n));
  if (al_eq(head(r), sym("ok"))) {
    return cons(true, xanStBumpVc(st, 1n, 1n));
  } else if (al_eq(head(r), sym("kernel-err"))) {
    return cons(null, tail(r));
  } else {
    return xanErrCat("Verification failed: could not prove ", desc);
  }
}

/** Prove integer equality v1 = v2 */
function xanVcProveIntEq(st, v1, v2, desc) {
  return xanLetOk((r1(xanVcProveLe(st, xanLinSub(xanLinVar(v1), xanLinVar(v2)), desc)))(), xanVcProveLe(r1, xanLinSub(xanLinVar(v2), xanLinVar(v1)), desc));
}

/** Prove range lo <= vid <= hi */
function xanVcProveRange(st, vid, lo, hi, desc) {
  return xanLetOk((r1(xanVcProveLe(st, xanLinAdd(xanLinVarC(vid, -1n), xanLinConst(lo)), (desc + " >= " + String(lo)))))(), xanVcProveLe(r1, xanLinAdd(xanLinVar(vid), xanLinConst((0n - hi))), (desc + " <= " + String(hi))));
}

/** Prove all states in a list are dead (used for proving any boolean condition!) */
function xanVcRefuteAllStates(sts, desc, vcAcc, certAcc) {
  if ((sts === null)) {
    return cons(true, cons(vcAcc, certAcc));
  } else {
    const st = head(sts);
    const r = xanProveRefutation(al_at(st, 3n), al_at(st, 4n), al_at(st, 5n), al_at(st, 0n), al_at(st, 1n));
    if (al_eq(head(r), sym("ok"))) {
      return xanVcRefuteAllStates(tail(sts), desc, al_wrap((vcAcc + 1n)), al_wrap((certAcc + 1n)));
    } else if (al_eq(head(r), sym("kernel-err"))) {
      return cons(null, tail(r));
    } else {
      return xanErrCat("Verification failed: could not prove ", desc);
    }
  }
}

/** Filter out provably dead states from a list (with branch limit!) */
function xanVcPruneStates(sts, acc) {
  if ((sts === null)) {
    return cons(true, reverse(acc));
  } else {
    const dr = xanStCheckDead(head(sts));
    if (al_eq(head(dr), sym("kernel-err"))) {
      return cons(null, tail(dr));
    } else if (al_eq(head(dr), sym("dead"))) {
      return xanVcPruneStates(tail(sts), acc);
    } else {
      return xanVcPruneStates(tail(sts), cons(tail(dr), acc));
    }
  }
}

/** Filter out provably dead (value, kind, state) evaluation branches using the kernel-gated refuter. */
function xanVcPruneBranches(brs, acc) {
  if ((brs === null)) {
    return cons(true, reverse(acc));
  } else {
    const br = head(brs);
    const dr = xanStCheckDead(al_at(br, 2n));
    if (al_eq(head(dr), sym("kernel-err"))) {
      return cons(null, tail(dr));
    } else if (al_eq(head(dr), sym("dead"))) {
      return xanVcPruneBranches(tail(brs), acc);
    } else {
      return xanVcPruneBranches(tail(brs), cons([al_at(br, 0n), al_at(br, 1n), tail(dr)], acc));
    }
  }
}

/** Does kind k occur in the kind list ks (exact `equal`, kinds may carry pattern or type text)? */
function xanEvKindInP(k, ks) {
  if ((ks === null)) {
    return null;
  } else if (al_equal(k, head(ks))) {
    return true;
  } else {
    return xanEvKindInP(k, tail(ks));
  }
}

/** Are terms a and b provably equal on this path (identical ids, or a kernel-certified refutation of a != b)? */
function xanEvTermEqP(st, a, b) {
  if ((a === b)) {
    return true;
  } else if ((!(al_equal(xanTermKind(a, al_at(st, 1n)), xanTermKind(b, al_at(st, 1n)))))) {
    return null;
  } else {
    return al_eq(head(xanStCheckDead(xanStAddTne(st, a, b))), sym("dead"));
  }
}

/** Are two term-id lists of equal length pairwise provably equal on this path? */
function xanEvTermsEqP(st, as, bs) {
  if (((as === null) && (bs === null))) {
    return true;
  } else if (((as === null) || (bs === null))) {
    return null;
  } else if (al_truthy(xanEvTermEqP(st, head(as), head(bs)))) {
    return xanEvTermsEqP(st, tail(as), tail(bs));
  } else {
    return null;
  }
}

/** Does the event log hold an event whose kind is in ks and whose terms are provably equal to tids? */
function xanEvLoggedP(st, ks, tids, evs) {
  if ((evs === null)) {
    return null;
  } else if ((al_truthy(xanEvKindInP(al_at(head(evs), 0n), ks)) &&
    al_truthy(xanEvTermsEqP(st, al_at(head(evs), 1n), tids)))) {
    return true;
  } else {
    return xanEvLoggedP(st, ks, tids, tail(evs));
  }
}

/** Append a path fact (never a runtime check) to the trap-event log in every mode, e.g. a `deriv` (r a b) entry. */
function xanStAddEvFact(st, kind, tids) {
  return xanStWithEvs(st, cons([kind, tids], xanStEvs(st)), xanStMode(st));
}

/**
 * Record an `int-ok` fact for every validated i64 constructor argument: a payload or generic field read back from the
 * freshly built value is bound unvalidated, yet is that same integer term. The fact only ever justifies such an exact
 * read-back (xan-ev-int-ok-rb-p), never a term that is merely provably equal to the argument.
 */
function xanStAddIntFacts(st, aids, aks) {
  if (((aids === null) || (aks === null))) {
    return st;
  } else if (al_eq(head(aks), sym("int"))) {
    return xanStAddIntFacts(xanStAddEvFact(st, sym("int-ok"), [head(aids)]), tail(aids), tail(aks));
  } else {
    return xanStAddIntFacts(st, tail(aids), tail(aks));
  }
}

/** Is term id x in the id list xs? */
function xanEvIdInP(x, xs) {
  if ((xs === null)) {
    return null;
  } else if ((x === head(xs))) {
    return true;
  } else {
    return xanEvIdInP(x, tail(xs));
  }
}

/** Seed the integer-known id set with the terms of logged int/fix61/raw64 checks (runtime checks that executed). */
function xanEvIntSeed(evs, acc) {
  if ((evs === null)) {
    return acc;
  } else if (al_truthy(xanEvKindInP(al_at(head(evs), 0n), [sym("int"), sym("fix"), sym("raw")]))) {
    return xanEvIntSeed(tail(evs), cons(head(al_at(head(evs), 1n)), acc));
  } else {
    return xanEvIntSeed(tail(evs), acc);
  }
}

/** Collect the argument term ids of the `int-ok` facts on this path (validated i64 constructor arguments). */
function xanEvIntOkIds(evs, acc) {
  if ((evs === null)) {
    return acc;
  } else if (al_eq(al_at(head(evs), 0n), sym("int-ok"))) {
    return xanEvIntOkIds(tail(evs), cons(head(al_at(head(evs), 1n)), acc));
  } else {
    return xanEvIntOkIds(tail(evs), acc);
  }
}

/**
 * Is term tid an exact read-back of a validated i64 constructor argument (an `int-ok` id in oks)? Either that argument's
 * own term (a match binder on a constructor term binds the payload term itself) or a struct accessor applied directly to
 * an `smake` term whose accessed argument is one. Structural only: a term that is merely provably equal to such an
 * argument (through a requires equality that never ran, say) is not a read-back, so an unrelated constructor call on a
 * validated x can never stand in for an integer check on an unvalidated element (rev-1 R34 HIGH-2).
 */
function xanEvIntOkRbP(st, tid, oks) {
  return al_or(
    xanEvIdInP(tid, oks),
    () => (() => {
      const d = (al_at(st, 1n)).get(tid);
      return (
        (!(d === null))
          ? (
            al_eq(al_at(d, 0n), sym("app"))
              ? (
                pairp(al_at(d, 1n))
                  ? (
                    al_eq(head(al_at(d, 1n)), sym("sget"))
                      ? (
                        pairp(al_at(d, 2n))
                          ? (() => {
                            const sd = (al_at(st, 1n)).get(head(al_at(d, 2n)));
                            return (
                              (!(sd === null))
                                ? (
                                  al_eq(al_at(sd, 0n), sym("app"))
                                    ? (
                                      pairp(al_at(sd, 1n))
                                        ? (
                                          al_eq(head(al_at(sd, 1n)), sym("smake"))
                                            ? (
                                              al_eq(tail(al_at(sd, 1n)), head(tail(al_at(d, 1n))))
                                                ? (() => {
                                                  const aid = nth(tail(tail(al_at(d, 1n))), al_at(sd, 2n));
                                                  return ((!(aid === null)) ? xanEvIdInP(aid, oks) : null);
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
      );
    })()
  );
}

/** Add every derivation operand that is an exact int-ok read-back to an integer-known id set. */
function xanEvIntRbSeed(st, evs, oks, acc) {
  if ((evs === null)) {
    return acc;
  } else if (al_eq(al_at(head(evs), 0n), sym("deriv"))) {
    const ids = al_at(head(evs), 1n);
    const a1 = (
      ((!(al_truthy(xanEvIdInP(nth(1n, ids), acc)))) &&
        al_truthy(xanEvIntOkRbP(st, nth(1n, ids), oks)))
        ? cons(nth(1n, ids), acc)
        : acc
    );
    const a2 = (
      ((!(al_truthy(xanEvIdInP(nth(2n, ids), a1)))) &&
        al_truthy(xanEvIntOkRbP(st, nth(2n, ids), oks)))
        ? cons(nth(2n, ids), a1)
        : a1
    );
    return xanEvIntRbSeed(st, tail(evs), oks, a2);
  } else {
    return xanEvIntRbSeed(st, tail(evs), oks, acc);
  }
}

/** One closure step over `deriv` (r a b) facts: r known gives a and b; a and b known give r. */
function xanEvIntStep(k, evs) {
  if ((evs === null)) {
    return k;
  } else {
    const e = head(evs);
    if ((!(al_eq(al_at(e, 0n), sym("deriv"))))) {
      return xanEvIntStep(k, tail(evs));
    } else {
      const ids = al_at(e, 1n);
      const r = nth(0n, ids);
      const a = nth(1n, ids);
      const b = nth(2n, ids);
      const k1 = (al_truthy(xanEvIdInP(r, k)) ? (() => {
        const ka = (al_truthy(xanEvIdInP(a, k)) ? k : cons(a, k));
        if (al_truthy(xanEvIdInP(b, ka))) {
          return ka;
        } else {
          return cons(b, ka);
        }
      })() : ((al_truthy(xanEvIdInP(a, k)) && al_truthy(xanEvIdInP(b, k))) ? cons(r, k) : k));
      return xanEvIntStep(k1, tail(evs));
    }
  }
}

/** Saturate the integer-known id set (each step only grows it; the ids are finite). */
function xanEvIntClose(k, evs) {
  const k2 = xanEvIntStep(k, evs);
  if ((xanProperListLen(k2) === xanProperListLen(k))) {
    return k;
  } else {
    return xanEvIntClose(k2, evs);
  }
}

/** Does some id of k provably equal term tid on this path? */
function xanEvAnyEqP(st, tid, k) {
  if ((k === null)) {
    return null;
  } else if (al_truthy(xanEvTermEqP(st, tid, head(k)))) {
    return true;
  } else {
    return xanEvAnyEqP(st, tid, tail(k));
  }
}

/**
 * Is "term tid is an exact integer" established on this path? Either by a logged int, fix61 or raw64 check (on tid or a
 * provably equal term), closed under derivations, or by an exact read-back of a validated constructor argument (the
 * read-back term itself, or a derivation closed over such read-backs and checks). int-ok facts never close through
 * provable equality: an argument x that some constructor received is not an integer check on any term equal to x.
 */
function xanEvIntKnownP(st, tid) {
  const evs = xanStEvs(st);
  const kc = xanEvIntClose(xanEvIntSeed(evs, null), evs);
  if (al_truthy(xanEvIdInP(tid, kc))) {
    return true;
  } else {
    const oks = xanEvIntOkIds(evs, null);
    if (((!(oks === null)) && al_truthy(xanEvIntOkRbP(st, tid, oks)))) {
      return true;
    } else if (((!(oks === null)) &&
      al_truthy(xanEvIdInP(tid, xanEvIntClose(xanEvIntRbSeed(st, evs, oks, kc), evs))))) {
      return true;
    } else {
      return xanEvAnyEqP(st, tid, kc);
    }
  }
}

/**
 * Is term tid integer-known from exact read-backs alone (an int-ok read-back, or a derivation closed over such
 * read-backs only), with no logged check and no provable equality involved?
 */
function xanEvIntRbKnownP(st, tid, oks) {
  return al_or(
    xanEvIntOkRbP(st, tid, oks),
    () => xanEvIdInP(tid, xanEvIntClose(xanEvIntRbSeed(st, xanStEvs(st), oks, null), xanStEvs(st)))
  );
}

/**
 * Can this runtime check never trap? An integer check on an exact read-back of a validated constructor argument (or on a
 * derivation over such read-backs), a two-operand numeric check on two of them, or a fix61/raw64 check on one whose range
 * is provable. Such a vacuous check is no trap event, so normal mode never logs it: re-reading x out of a constructor of x
 * tests nothing, and must never stand in for a real check on another term that a requires equality equates with x
 * (rev-1 R34 HIGH-2). In check mode the same check is still justified through xan-ev-int-known-p.
 */
function xanEvVacuousP(st, kind, tids) {
  const oks = xanEvIntOkIds(xanStEvs(st), null);
  if ((oks === null)) {
    return null;
  } else if (al_eq(kind, sym("int"))) {
    return xanEvIntRbKnownP(st, head(tids), oks);
  } else if ((al_eq(kind, sym("num2")) || al_eq(kind, sym("num2d")) || al_eq(kind, sym("num2i")))) {
    return (
      al_truthy(xanEvIntRbKnownP(st, head(tids), oks))
        ? xanEvIntRbKnownP(st, head(tail(tids)), oks)
        : null
    );
  } else if ((al_eq(kind, sym("fix")) || al_eq(kind, sym("raw")))) {
    return (
      al_truthy(xanEvIntRbKnownP(st, head(tids), oks))
        ? head((
          al_eq(kind, sym("fix"))
            ? xanVcProveRange(st, head(tids), xanFxMin(), xanFxMax(), "vacuous fix61 check")
            : xanVcProveRange(st, head(tids), xanI64RawMin(), xanI64RawMax(), "vacuous raw64 check")
        ))
        : null
    );
  } else {
    return null;
  }
}

/**
 * Error for a runtime check that the other body never performed (so one body may trap where the other returns); the
 * equivalence driver prefixes the function name.
 */
function xanEvFail(kind) {
  return cons(
    null,
    ("runtime check (" + formatSexp(kind) + ") performed by one body is missing from the other, so one may trap where the other returns")
  );
}

/**
 * Justify one check-mode event: an identical-kind logged event on provably equal terms, an integer check implied
 * by a logged integer/range check (two known-integer operands never trap: a divisor was proved nonzero on this path),
 * or a fix61/raw64 range provable from the path once integrality is known.
 */
function xanEvJustify(st, kind, tids) {
  if (al_truthy(xanEvLoggedP(st, (al_eq(kind, sym("raw")) ? [sym("raw"), sym("fix")] : [kind]), tids, xanStEvs(st)))) {
    return cons(true, st);
  } else if ((al_eq(kind, sym("int")) && al_truthy(xanEvIntKnownP(st, head(tids))))) {
    return cons(true, st);
  } else if (((al_eq(kind, sym("num2")) || al_eq(kind, sym("num2d")) || al_eq(kind, sym("num2i"))) &&
    al_truthy(xanEvIntKnownP(st, head(tids))) &&
    al_truthy(xanEvIntKnownP(st, head(tail(tids)))))) {
    return cons(true, st);
  } else if (((al_eq(kind, sym("fix")) || al_eq(kind, sym("raw"))) &&
    al_truthy(xanEvIntKnownP(st, head(tids))))) {
    const r = (
      al_eq(kind, sym("fix"))
        ? xanVcProveRange(st, head(tids), xanFxMin(), xanFxMax(), "equivalence fix61 check")
        : xanVcProveRange(st, head(tids), xanI64RawMin(), xanI64RawMax(), "equivalence raw64 check")
    );
    if (al_truthy(head(r))) {
      return r;
    } else {
      return xanEvFail(kind);
    }
  } else {
    return xanEvFail(kind);
  }
}

/**
 * Record (normal mode), justify (check mode) or ignore (mode 'off) one runtime-check event on a path state; a check that
 * can never trap (xan-ev-vacuous-p) is not recorded.
 */
function xanStEvent(st, kind, tids) {
  const m = xanStMode(st);
  if ((m === null)) {
    if (al_truthy(xanEvVacuousP(st, kind, tids))) {
      return cons(true, st);
    } else {
      return cons(true, xanStWithEvs(st, cons([kind, tids], xanStEvs(st)), null));
    }
  } else if (al_eq(m, sym("off"))) {
    return cons(true, st);
  } else {
    return xanEvJustify(st, kind, tids);
  }
}

/** Silence event logging/checking on a state (contract evaluation is never executed by compiled code). */
function xanStEvOff(st) {
  return xanStWithEvs(st, xanStEvs(st), sym("off"));
}

/** True only in equivalence check mode, where trap-based assumptions are skipped until their event is justified. */
function xanStCheckingP(st) {
  return al_eq(xanStMode(st), true);
}

/** Restore the trap-event log and mode of `from` onto `st` after a silenced contract evaluation. */
function xanStEvRestore(st, from) {
  return xanStWithEvs(st, xanStEvs(from), xanStMode(from));
}

/** Restore the trap-event log and mode of `from` onto every state in a list. */
function xanStEvRestoreList(sts, from, acc) {
  if ((sts === null)) {
    return reverse(acc);
  } else {
    return xanStEvRestoreList(tail(sts), from, cons(xanStEvRestore(head(sts), from), acc));
  }
}

/** Reset each (env . state) pair to an empty trap-event log in normal mode (the entry state after a silenced requires). */
function xanStEvResetEsts(ests, acc) {
  if ((ests === null)) {
    return reverse(acc);
  } else {
    return xanStEvResetEsts(tail(ests), cons(cons(head(head(ests)), xanStWithEvs(tail(head(ests)), null, null)), acc));
  }
}

/**
 * Global VC Environment accessors
 * genv = (vec smap dmap vmap fnmap tsigs cg cur-fn cur-p-ids cur-decs cur-adt-ps inline-depth sopmap tctx)
 * Return the struct declarations map from the global VC environment.
 */
function xanGeSmap(g) {
  return al_at(g, 0n);
}

/** Return the ADT data declarations map from the global VC environment. */
function xanGeDmap(g) {
  return al_at(g, 1n);
}

/** Return the ADT variant-to-declaration map from the global VC environment. */
function xanGeVmap(g) {
  return al_at(g, 2n);
}

/** Return the parsed defun declarations map from the global VC environment. */
function xanGeFnmap(g) {
  return al_at(g, 3n);
}

/** Return the verified typed function signatures map from the global VC environment. */
function xanGeTsigs(g) {
  return al_at(g, 4n);
}

/** Return the pure function call graph from the global VC environment. */
function xanGeCg(g) {
  return al_at(g, 5n);
}

/** Return the currently verified function name (or nil in contract/equiv contexts to disable self-IH). */
function xanGeCurFn(g) {
  return al_at(g, 6n);
}

/** Return the symbolic parameter term IDs of the currently verified function. */
function xanGeCurPids(g) {
  return al_at(g, 7n);
}

/** Return the evaluated entry decreases-measure term IDs for the currently verified recursive function. */
function xanGeCurDecs(g) {
  return al_at(g, 8n);
}

/** Return the (param-index . term-id) list of ADT parameters used for structural termination. */
function xanGeCurAdts(g) {
  return al_at(g, 9n);
}

/** Return the current non-recursive callee inlining depth (capped at 4). */
function xanGeIdepth(g) {
  return al_at(g, 10n);
}

/** Return the struct operator lookup table (make-S, S-f, S-with-f) from the global VC environment. */
function xanGeSopmap(g) {
  return al_at(g, 11n);
}

/** Return the type resolution context (vec tmap norm-amap tp-bind tp-set ep-set) from the global VC environment. */
function xanGeTctx(g) {
  return al_at(g, 12n);
}

/** Return type parameter kinds for annotations in the current function's expressions. */
function xanGeTparams(g) {
  const tc = al_vec_get_or(g, 12n, null);
  if ((tc === null)) {
    return null;
  } else {
    return al_at(tc, 2n);
  }
}

/** Change lexical type scope when entering a callee while preserving the verification context. */
function xanGeWithScope(g, depth, tpBind) {
  const otctx = al_vec_get_or(g, 12n, null);
  const ntctx = (
    (otctx === null)
      ? null
      : [al_at(otctx, 0n), al_at(otctx, 1n), tpBind, al_at(otctx, 3n), al_at(otctx, 4n)]
  );
  return [
    al_at(g, 0n),
    al_at(g, 1n),
    al_at(g, 2n),
    al_at(g, 3n),
    al_at(g, 4n),
    al_at(g, 5n),
    al_at(g, 6n),
    al_at(g, 7n),
    al_at(g, 8n),
    al_at(g, 9n),
    depth,
    al_at(g, 11n),
    ntctx
  ];
}

/** Clone the global VC environment for inlining a callee with updated depth and callee type context. */
function xanGeWithInline(g, d, newTctx) {
  return [
    al_at(g, 0n),
    al_at(g, 1n),
    al_at(g, 2n),
    al_at(g, 3n),
    al_at(g, 4n),
    al_at(g, 5n),
    al_at(g, 6n),
    al_at(g, 7n),
    al_at(g, 8n),
    al_at(g, 9n),
    d,
    al_at(g, 11n),
    newTctx
  ];
}

/** Clone the global VC environment for verifying a lambda body with self-recursion IH disabled. */
function xanGeForLambda(g) {
  return [
    al_at(g, 0n),
    al_at(g, 1n),
    al_at(g, 2n),
    al_at(g, 3n),
    al_at(g, 4n),
    al_at(g, 5n),
    null,
    al_at(g, 7n),
    null,
    al_at(g, 9n),
    al_at(g, 10n),
    al_at(g, 11n),
    al_at(g, 12n)
  ];
}

/** Constrain vlen(vid) = N for a fixed-arity (tuple T1 ... TN) symbolic term. */
function xanStAssumeTupleLen(st, vid, tk) {
  const n = xanProperListLen(tail(tk));
  const lr = xanStVlen(st, vid);
  return xanStAddEqInt(tail(lr), xanLinAdd(xanLinVar(head(lr)), xanLinConst((0n - n))));
}

/** Resolve a raw type expression inside a function body (bind/mv-let/lambda) into (expanded-type . kind). */
function xanVcResolveLocalKind(rawTy, genv, allowVal, ctx) {
  const tctx = xanGeTctx(genv);
  const tmap = al_at(tctx, 0n);
  const normAmap = al_at(tctx, 1n);
  const tpBind = al_at(tctx, 2n);
  const tpSet = al_at(tctx, 3n);
  const epSet = al_at(tctx, 4n);
  return xanLetOk((exp(
    (
      al_truthy(allowVal)
        ? xanResolveRetTypeExpr(rawTy, tmap, normAmap, tpSet, epSet, ctx)
        : xanResolveTypeExpr(rawTy, tmap, normAmap, tpSet, epSet, ctx)
    )
  ))(), (al_truthy(xanTypeMentionsFutureP(exp, xanGeSmap(genv), xanGeDmap(genv), new Map())) ? cons(
    null,
    ("Verification error in " + ctx + ": future / (future T) is impure concurrency and fails closed")
  ) : (() => {
    const k = xanTypeKind(exp, xanGeSmap(genv), xanGeDmap(genv), tpBind);
    if ((k === null)) {
      return cons(null, ("Unmodeled type in " + ctx + ": " + String(exp)));
    } else {
      return cons(true, cons(exp, k));
    }
  })()));
}

/** Build type-param binding map from formal tparams and actual type-arg kinds */
function xanBindTparams(tps, ks, m) {
  if (((tps === null) || (ks === null))) {
    return m;
  } else {
    return xanBindTparams(tail(tps), tail(ks), mapPut(m, head(tps), head(ks)));
  }
}

/**
 * Unify formal type expression against actual kind to infer polymorphic type parameters (an unvalidated actual
 * binds through its validated shape; trust is tracked on values, never inside type arguments).
 */
function xanUnifyOne(fty, ak0, tpSet, bind) {
  const ak = xanStripUtd(ak0);
  if ((symbolp(fty) && tpSet.has(fty))) {
    if (bind.has(fty)) {
      const prev = bind.get(fty);
      if (al_truthy(xanKindCompatP(ak, prev))) {
        return cons(true, bind);
      } else if ((al_eq(prev, sym("empty-list")) && al_truthy(xanListKindP(ak)))) {
        return cons(true, mapPut(bind, fty, ak));
      } else if ((al_eq(prev, sym("null")) &&
        (al_truthy(xanListKindP(ak)) || al_truthy(xanOptKindP(ak)) || al_eq(ak, sym("bool"))))) {
        return cons(true, mapPut(bind, fty, ak));
      } else {
        return cons(null, null);
      }
    } else {
      return cons(true, mapPut(bind, fty, ak));
    }
  } else if ((pairp(fty) && al_truthy(xanProperListP(fty)) && symbolp(head(fty)))) {
    const hs = stringDowncase(String(head(fty)));
    const n = xanProperListLen(fty);
    if ((al_equal(hs, "?") && (n === 2n))) {
      if (al_truthy(xanOptKindP(ak))) {
        return xanUnifyOne(head(tail(fty)), tail(ak), tpSet, bind);
      } else if (al_eq(ak, sym("null"))) {
        return cons(true, bind);
      } else {
        return xanUnifyOne(head(tail(fty)), ak, tpSet, bind);
      }
    } else if ((al_equal(hs, "tuple") && (n >= 2n) && al_truthy(xanTupleKindP(ak)))) {
      return xanUnifyList(tail(fty), tail(ak), tpSet, bind);
    } else if ((al_equal(hs, "values") && (n >= 2n) && al_truthy(xanValuesKindP(ak)))) {
      return xanUnifyList(tail(fty), tail(ak), tpSet, bind);
    } else if ((al_equal(hs, "list") && (n === 2n) && pairp(ak) && al_eq(head(ak), sym("list")))) {
      return xanUnifyOne(head(tail(fty)), tail(ak), tpSet, bind);
    } else if ((al_equal(hs, "pid") && (n === 2n) && pairp(ak) && al_eq(head(ak), sym("pid")))) {
      return xanUnifyOne(head(tail(fty)), tail(ak), tpSet, bind);
    } else if ((al_equal(hs, "or") &&
      (n >= 3n) &&
      al_truthy(xanUnionKindP(ak)) &&
      (xanProperListLen(tail(fty)) === xanProperListLen(tail(ak))))) {
      return xanUnifyList(tail(fty), tail(ak), tpSet, bind);
    } else if (((al_equal(hs, "vec") || al_equal(hs, "!vec")) &&
      (n === 2n) &&
      pairp(ak) &&
      al_eq(head(ak), sym("vec")))) {
      return xanUnifyOne(head(tail(fty)), tail(ak), tpSet, bind);
    } else if ((al_equal(hs, "pvec") && (n === 2n) && pairp(ak) && al_eq(head(ak), sym("pvec")))) {
      return xanUnifyOne(head(tail(fty)), tail(ak), tpSet, bind);
    } else if (((al_equal(hs, "map") || al_equal(hs, "!map")) &&
      (n === 3n) &&
      pairp(ak) &&
      al_eq(head(ak), sym("map")) &&
      pairp(tail(ak)))) {
      return xanLetOk((b1(xanUnifyOne(nth(1n, fty), head(tail(ak)), tpSet, bind)))(), xanUnifyOne(nth(2n, fty), tail(tail(ak)), tpSet, b1));
    } else if ((al_equal(hs, "pair") &&
      (n === 3n) &&
      pairp(ak) &&
      al_eq(head(ak), sym("pair")) &&
      pairp(tail(ak)))) {
      return xanLetOk((b1(xanUnifyOne(nth(1n, fty), head(tail(ak)), tpSet, bind)))(), xanUnifyOne(nth(2n, fty), tail(tail(ak)), tpSet, b1));
    } else if ((al_equal(hs, "fn") &&
      ((n === 3n) || (n === 4n)) &&
      al_truthy(xanProperListP(nth(1n, fty))) &&
      pairp(ak) &&
      (al_eq(head(ak), sym("fn")) || al_eq(head(ak), sym("fn-eff"))))) {
      const akBody = (al_eq(head(ak), sym("fn-eff")) ? tail(tail(ak)) : tail(ak));
      if (pairp(akBody)) {
        return xanLetOk((b1(xanUnifyList(nth(1n, fty), head(akBody), tpSet, bind)))(), xanUnifyOne(nth(2n, fty), tail(akBody), tpSet, b1));
      } else {
        return cons(true, bind);
      }
    } else if ((pairp(ak) &&
      (al_eq(head(ak), sym("struct")) || al_eq(head(ak), sym("data"))) &&
      al_eq(head(fty), head(tail(ak))))) {
      return xanUnifyList(tail(fty), tail(tail(ak)), tpSet, bind);
    } else {
      return cons(true, bind);
    }
  } else {
    return cons(true, bind);
  }
}

/** Pointwise-unify formal field types against actual argument kinds to infer generic type parameters. */
function xanUnifyList(ftys, aks, tpSet, bind) {
  if (((ftys === null) && (aks === null))) {
    return cons(true, bind);
  } else if (((ftys === null) || (aks === null))) {
    return cons(null, null);
  } else {
    return xanLetOk((r(xanUnifyOne(head(ftys), head(aks), tpSet, bind)))(), xanUnifyList(tail(ftys), tail(aks), tpSet, r));
  }
}

/** Extract the list of raw field type expressions from (field-name . field-type) specs. */
function xanExtractFieldTypes(fspecs, acc) {
  if ((fspecs === null)) {
    return reverse(acc);
  } else {
    return xanExtractFieldTypes(tail(fspecs), cons(tail(head(fspecs)), acc));
  }
}

/** Resolve every formal type parameter against a unification map, failing if any remains unconstrained. */
function xanResolveTpArgs(tps, bind, acc) {
  if ((tps === null)) {
    return cons(true, reverse(acc));
  } else if (bind.has(head(tps))) {
    return xanResolveTpArgs(tail(tps), bind, cons(bind.get(head(tps)), acc));
  } else {
    return cons(null, null);
  }
}

/** Lookup struct op kind: returns nil or (vec 'make sname) | (vec 'get sname fidx fty) | (vec 'with sname fidx fty) */
function xanLookupStructOp(sym_2, smap, snames) {
  if ((snames === null)) {
    return null;
  } else {
    const sn = head(snames);
    const sstr = stringDowncase(String(sn));
    const srec = smap.get(sn);
    const fields = al_at(srec, 1n);
    if (al_eq(sym_2, sym_2(("make-" + sstr)))) {
      return [sym("make"), sn, srec];
    } else {
      const fr = xanLookupStructFieldOp(sym_2, sstr, sn, srec, fields, 0n);
      if ((!(fr === null))) {
        return fr;
      } else {
        return xanLookupStructOp(sym_2, smap, tail(snames));
      }
    }
  }
}

/** Match a symbol against a struct's generated field accessor (S-f) or updater (S-with-f) names. */
function xanLookupStructFieldOp(sym_2, sstr, sn, srec, fields, idx) {
  if ((fields === null)) {
    return null;
  } else {
    const f = head(fields);
    const fstr = stringDowncase(String(head(f)));
    if (al_eq(sym_2, sym_2((sstr + "-" + fstr)))) {
      return [sym("get"), sn, srec, idx, tail(f)];
    } else if (al_eq(sym_2, sym_2((sstr + "-with-" + fstr)))) {
      return [sym("with"), sn, srec, idx, tail(f)];
    } else {
      return xanLookupStructFieldOp(sym_2, sstr, sn, srec, tail(fields), al_wrap((idx + 1n)));
    }
  }
}

/**
 * Evaluate a list of argument expressions sequentially across branches
 * Returns (cons t (list (vec arg-ids arg-kinds st))) | (cons nil err)
 * Evaluate argument expressions with optional per-argument expected kinds (bidirectional inference)
 */
function xanVcEvalArgsTyped(args, expKs, env, st, genv) {
  return xanVcEvalArgsTypedLoop(args, expKs, env, [[null, null, st]], genv);
}

/** Sequentially symbolically evaluate argument expressions across live branches with a 128-branch explosion cap. */
/** @param {readonly unknown[]} args @param {readonly unknown[]} expKs */
function xanVcEvalArgsTypedLoop(args, expKs, env, accBrs, genv) {
  if ((args === null)) {
    return cons(true, xanVcRevArgBrs(accBrs, null));
  } else {
    const ek = al_list_head_or(expKs, null);
    const nextEks = (pairp(expKs) ? tail(expKs) : null);
    return xanLetOk((r(xanVcEvalArgsStepK(head(args), ek, env, accBrs, genv, null)))(), (
      (xanProperListLen(r) > 128n)
        ? cons(null, "Verification failed: branch explosion limit (128) exceeded")
        : xanVcEvalArgsTypedLoop(tail(args), nextEks, env, r, genv)
    ));
  }
}

/** Evaluate one argument expression with its expected kind across all currently accumulated branches. */
function xanVcEvalArgsStepK(arg, ek, env, brs, genv, acc) {
  if ((brs === null)) {
    return cons(true, reverse(acc));
  } else {
    const b = head(brs);
    return xanLetOk((er(xanVcEval(arg, env, al_at(b, 2n), genv, ek)))(nacc(xanVcAppendArgResults(er, al_at(b, 0n), al_at(b, 1n), acc))), xanVcEvalArgsStepK(arg, ek, env, tail(brs), genv, nacc));
  }
}

/** Derive bidirectional expected field kinds for an ADT constructor call from an outer expected data kind. */
function xanVcExpectedAdtArgKs(cname, genv, expK) {
  const vrec = xanGeVmap(genv).get(cname);
  const dname = al_at(vrec, 0n);
  const fspecs = al_at(vrec, 2n);
  if ((pairp(expK) && al_eq(head(expK), sym("data")) && al_eq(head(tail(expK)), dname))) {
    const drec = xanGeDmap(genv).get(dname);
    const tpBind = xanBindTparams(al_at(drec, 0n), tail(tail(expK)), new Map());
    const fkr = xanVcFieldKinds(fspecs, xanGeSmap(genv), xanGeDmap(genv), tpBind, null);
    if (al_truthy(head(fkr))) {
      return tail(fkr);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Derive bidirectional expected field kinds for a make-S call from an outer expected struct kind. */
function xanVcExpectedStructArgKs(sinfo, genv, expK) {
  if (al_eq(al_at(sinfo, 0n), sym("make"))) {
    const sn = al_at(sinfo, 1n);
    const srec = al_at(sinfo, 2n);
    const fspecs = al_at(srec, 1n);
    if ((pairp(expK) && al_eq(head(expK), sym("struct")) && al_eq(head(tail(expK)), sn))) {
      const tpBind = xanBindTparams(al_at(srec, 0n), tail(tail(expK)), new Map());
      const fkr = xanVcFieldKinds(fspecs, xanGeSmap(genv), xanGeDmap(genv), tpBind, null);
      if (al_truthy(head(fkr))) {
        return tail(fkr);
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Symbolically evaluate a call's argument list without bidirectional expected kinds. */
function xanVcEvalArgs(args, env, st, genv) {
  return xanVcEvalArgsTyped(args, null, env, st, genv);
}

/** Untyped-expectation sequential argument evaluator enforcing the 128-branch cap. */
function xanVcEvalArgsLoop(args, env, accBrs, genv) {
  if ((args === null)) {
    return cons(true, xanVcRevArgBrs(accBrs, null));
  } else {
    return xanLetOk((r(xanVcEvalArgsStep(head(args), env, accBrs, genv, null)))(), (
      (xanProperListLen(r) > 128n)
        ? cons(null, "Verification failed: branch explosion limit (128) exceeded")
        : xanVcEvalArgsLoop(tail(args), env, r, genv)
    ));
  }
}

/** Reverse accumulated per-branch argument ID and kind lists back into left-to-right argument order. */
function xanVcRevArgBrs(brs, acc) {
  if ((brs === null)) {
    return reverse(acc);
  } else {
    const b = head(brs);
    return xanVcRevArgBrs(tail(brs), cons([reverse(al_at(b, 0n)), reverse(al_at(b, 1n)), al_at(b, 2n)], acc));
  }
}

/** Evaluate one argument expression without an expected kind across all current branches. */
function xanVcEvalArgsStep(arg, env, brs, genv, acc) {
  if ((brs === null)) {
    return cons(true, reverse(acc));
  } else {
    const b = head(brs);
    return xanLetOk((er(xanVcEval(arg, env, al_at(b, 2n), genv, null)))(nacc(xanVcAppendArgResults(er, al_at(b, 0n), al_at(b, 1n), acc))), xanVcEvalArgsStep(arg, env, tail(brs), genv, nacc));
  }
}

/** Extend accumulated argument ID/kind prefixes with each branch, rejecting multi-value (values ...) args. */
function xanVcAppendArgResults(resBrs, prevIds, prevKs, acc) {
  if ((resBrs === null)) {
    return cons(true, acc);
  } else {
    const rb = head(resBrs);
    if (al_truthy(xanValuesKindP(al_at(rb, 1n)))) {
      return cons(null, "Multi-value (values ...) cannot be used in a single-value argument position");
    } else {
      return xanVcAppendArgResults(tail(resBrs), prevIds, prevKs, cons([cons(al_at(rb, 0n), prevIds), cons(al_at(rb, 1n), prevKs), al_at(rb, 2n)], acc));
    }
  }
}

/** Prove predicate pred holds on state st -> (cons t st-bumped) | (cons nil err) */
function xanVcProvePred(pred, env, st, genv, desc) {
  return xanLetOk((cr(xanVcEvalCond(pred, env, st, genv)))(), (() => {
    const fsts = tail(cr);
    return xanLetOk((counts(xanVcRefuteAllStates(fsts, desc, 0n, 0n)))(), cons(true, xanStBumpVc(st, ((head(counts) === 0n) ? 1n : head(counts)), tail(counts))));
  })());
}

/** Assume predicate pred holds on a list of states -> (cons t true-states) | (cons nil err) */
function xanVcAssumePredList(pred, env, sts, genv, acc) {
  if ((sts === null)) {
    return xanVcPruneStates(reverse(acc), null);
  } else {
    return xanLetOk((cr(xanVcEvalCond(pred, env, head(sts), genv)))(), xanVcAssumePredList(pred, env, tail(sts), genv, xanRevAppend(head(cr), acc)));
  }
}

/** Progressively assume a sequence of contract precondition predicates, pruning dead states after each. */
function xanVcAssumePreds(preds, env, sts, genv) {
  if ((preds === null)) {
    return cons(true, sts);
  } else {
    return xanLetOk((r(xanVcAssumePredList(head(preds), env, sts, genv, null)))(), xanVcAssumePreds(tail(preds), env, r, genv));
  }
}

/** Prove every predicate in a contract clause list (requires or ensures) holds on a symbolic state. */
function xanVcProvePredsOnSt(preds, env, st, genv, ctx) {
  if ((preds === null)) {
    return cons(true, st);
  } else {
    return xanLetOk((r(xanVcProvePred(head(preds), env, st, genv, ctx)))(), xanVcProvePredsOnSt(tail(preds), env, r, genv, ctx));
  }
}

/** Evaluate a condition expression into (cons t (cons true-states false-states)) | (cons nil err) */
function xanVcEvalCond(expr, env, st, genv) {
  if (al_eq(expr, true)) {
    return cons(true, cons([st], null));
  } else if ((expr === null)) {
    return cons(true, cons(null, [st]));
  } else if (symbolp(expr)) {
    if ((!env.has(expr))) {
      return xanErrCat("Unbound variable in condition: ", String(expr));
    } else {
      const bk = env.get(expr);
      const vid = head(bk);
      const k = tail(bk);
      if (al_eq(k, sym("null"))) {
        return cons(true, cons(null, [st]));
      } else if ((!al_truthy(xanBoolishKindP(k)))) {
        return xanErrCat("Non-bool variable used as condition: ", String(expr));
      } else {
        return xanLetOk((tPr(xanVcPruneStates([xanStAddTne(st, vid, xanStFalseId())], null)))(fPr(xanVcPruneStates([xanStAddTeq(st, vid, xanStFalseId())], null))), cons(true, cons(tPr, fPr)));
      }
    }
  } else if ((pairp(expr) && al_truthy(xanProperListP(expr)) && symbolp(head(expr)))) {
    const hd = head(expr);
    const args = tail(expr);
    const alen = xanProperListLen(args);
    if (env.has(hd)) {
      return cons(null, ("Hygiene violation: cannot call local variable '" + String(hd) + "' in condition"));
    } else if (al_eq(hd, sym("not"))) {
      if ((!(alen === 1n))) {
        return xanErrCat("Arity error: 'not' expects 1 argument, got ", String(alen));
      } else {
        return xanLetOk((r(xanVcEvalCond(head(args), env, st, genv)))(), cons(true, cons(tail(r), head(r))));
      }
    } else if (al_eq(hd, sym("and"))) {
      return xanVcCondAnd(args, env, [st], null, genv);
    } else if (al_eq(hd, sym("or"))) {
      return xanVcCondOr(args, env, null, [st], genv);
    } else if ((al_eq(hd, sym("<")) ||
      al_eq(hd, sym("<=")) ||
      al_eq(hd, sym(">")) ||
      al_eq(hd, sym(">=")) ||
      al_eq(hd, sym("=")) ||
      al_eq(hd, sym("fx<")) ||
      al_eq(hd, sym("fx<=")) ||
      al_eq(hd, sym("fx>")) ||
      al_eq(hd, sym("fx>=")) ||
      al_eq(hd, sym("fx=")))) {
      if ((!(alen === 2n))) {
        return cons(null, ("Arity error: '" + String(hd) + "' expects 2 arguments, got " + String(alen)));
      } else {
        const isFx = (
          al_eq(hd, sym("fx<")) ||
          (
            al_eq(hd, sym("fx<=")) ||
            (al_eq(hd, sym("fx>")) || (al_eq(hd, sym("fx>=")) || al_eq(hd, sym("fx="))))
          )
        );
        return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcCondCmpBrs(hd, isFx, ar, null, null));
      }
    } else if (al_eq(hd, sym("equal"))) {
      if ((!(alen === 2n))) {
        return xanErrCat("Arity error: 'equal' expects 2 arguments, got ", String(alen));
      } else {
        return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcCondEqualBrs(ar, genv, null, null));
      }
    } else if (al_eq(hd, sym("eq"))) {
      if ((!(alen === 2n))) {
        return xanErrCat("Arity error: 'eq' expects 2 arguments, got ", String(alen));
      } else {
        return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcCondEqBrs(ar, null, null));
      }
    } else if ((al_eq(hd, sym("null")) || al_eq(hd, sym("pairp")))) {
      if ((!(alen === 1n))) {
        return cons(null, ("Arity error: '" + String(hd) + "' expects 1 argument, got " + String(alen)));
      } else {
        return xanLetOk((ar(xanVcEval(head(args), env, st, genv, null)))(), xanVcCondListPred(hd, ar, null, null));
      }
    } else if (al_truthy(xanTypePredOpP(hd))) {
      if ((!(alen === 1n))) {
        return cons(null, ("Arity error: '" + String(hd) + "' expects 1 argument, got " + String(alen)));
      } else {
        return xanLetOk((ar(xanVcEval(head(args), env, st, genv, null)))(), xanVcCondTypePred(hd, ar, null, null));
      }
    } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*")))) {
      if ((alen < 2n)) {
        return cons(null, ("Malformed " + String(hd) + " in condition"));
      } else {
        return xanLetOk((br(xanVcEvalLetBinds(head(args), env, [cons(env, st)], al_eq(hd, sym("let*")), genv)))(), xanVcCondOverEnvSts(tail(args), br, genv, null, null));
      }
    } else {
      return xanLetOk((er(xanVcEval(expr, env, st, genv, sym("bool"))))(), xanVcCondFromBoolBrs(er, null, null));
    }
  } else {
    return cons(null, "Unsupported expression in boolean condition");
  }
}

/** Extract bare states from a list of (env . state) pairs. */
function xanVcEstsStates(ests, acc) {
  if ((ests === null)) {
    return reverse(acc);
  } else {
    return xanVcEstsStates(tail(ests), cons(tail(head(ests)), acc));
  }
}

/** Symbolically split states across short-circuiting (and ...), narrowing non-null vars across conjuncts. */
function xanVcCondAndEsts(args, tests, fsts, genv) {
  if (((args === null) || (tests === null))) {
    return cons(true, cons(xanVcEstsStates(tests, null), fsts));
  } else {
    return xanLetOk((r(xanVcCondMapEsts(head(args), tests, genv, null, null)))(), xanVcCondAndEsts(tail(args), head(r), xanAppendFast(fsts, xanVcEstsStates(tail(r), null)), genv));
  }
}

/** Symbolically split states across short-circuiting (and ...), collecting surviving true and false path sets. */
function xanVcCondAnd(args, env, tsts, fsts, genv) {
  return xanVcCondAndEsts(args, xanVcTagEnv(env, tsts, null), fsts, genv);
}

/** Symbolically split states across short-circuiting (or ...), narrowing non-null vars across falsy disjuncts. */
function xanVcCondOrEsts(args, tsts, fests, genv) {
  if (((args === null) || (fests === null))) {
    return cons(true, cons(tsts, xanVcEstsStates(fests, null)));
  } else {
    return xanLetOk((r(xanVcCondMapEsts(head(args), fests, genv, null, null)))(), xanVcCondOrEsts(tail(args), xanAppendFast(tsts, xanVcEstsStates(head(r), null)), tail(r), genv));
  }
}

/** Symbolically split states across short-circuiting (or ...), collecting surviving true and false path sets. */
function xanVcCondOr(args, env, tsts, fsts, genv) {
  return xanVcCondOrEsts(args, tsts, xanVcTagEnv(env, fsts, null), genv);
}

/** Evaluate a boolean predicate across a list of states and partition into true- and false-state lists. */
function xanVcCondMapList(pred, env, sts, genv, tacc, facc) {
  if ((sts === null)) {
    return cons(true, cons(reverse(tacc), reverse(facc)));
  } else {
    return xanLetOk((r(xanVcEvalCond(pred, env, head(sts), genv)))(), xanVcCondMapList(pred, env, tail(sts), genv, xanRevAppend(head(r), tacc), xanRevAppend(tail(r), facc)));
  }
}

/** Evaluate a let/let* body as a boolean condition across each bound (env . state) branch. */
function xanVcCondOverEnvSts(body, ests, genv, tacc, facc) {
  if ((ests === null)) {
    return cons(true, cons(reverse(tacc), reverse(facc)));
  } else {
    const es = head(ests);
    const env1 = head(es);
    const st1 = tail(es);
    if ((tail(body) === null)) {
      return xanLetOk((r(xanVcEvalCond(head(body), env1, st1, genv)))(), xanVcCondOverEnvSts(body, tail(ests), genv, xanRevAppend(head(r), tacc), xanRevAppend(tail(r), facc)));
    } else {
      return xanLetOk((er(xanVcEvalProgn(body, env1, st1, genv, sym("bool"))))(fr(xanVcCondFromBoolBrs(er, null, null))), xanVcCondOverEnvSts(body, tail(ests), genv, xanRevAppend(head(fr), tacc), xanRevAppend(tail(fr), facc)));
    }
  }
}

/** Split bool-valued expression branches into truthy (val != nil) and falsy (val = nil) path states. */
function xanVcCondFromBoolBrs(brs, tacc, facc) {
  if ((brs === null)) {
    return xanLetOk((tp(xanVcPruneStates(reverse(tacc), null)))(fp(xanVcPruneStates(reverse(facc), null))), cons(true, cons(tp, fp)));
  } else {
    const b = head(brs);
    const vid = al_at(b, 0n);
    const k = al_at(b, 1n);
    const st = al_at(b, 2n);
    if ((!al_truthy(xanBoolishKindP(k)))) {
      return xanErrCat("Expected bool expression in condition, got ", String(k));
    } else {
      return xanVcCondFromBoolBrs(tail(brs), cons(xanStAddTne(st, vid, xanStFalseId()), tacc), cons(xanStAddTeq(st, vid, xanStFalseId()), facc));
    }
  }
}

/**
 * Admissible int operand kinds for a comparison (or a validated-result arithmetic op): both validated, or exactly
 * one unvalidated and non-fx (the runtime traps on any non-integer operand there, so exact integer semantics hold).
 */
function xanIntOperandsOkP(ka, kb, isFx) {
  return (
    (al_eq(ka, sym("int")) && al_eq(kb, sym("int")))
      ? true
      : (
        (!al_truthy(isFx))
          ? al_or(
            (al_eq(ka, sym("int")) ? xanUtdIntP(kb) : null),
            () => (al_truthy(xanUtdIntP(ka)) ? al_eq(kb, sym("int")) : null)
          )
          : null
      )
  );
}

/**
 * Result kind of a non-fx int arithmetic op, or nil when inadmissible: two unvalidated operands give an unvalidated
 * result (float + float does not trap), any validated operand gives a validated int (mixed operands trap).
 */
function xanArithResultKind(ka, kb, isFx) {
  if (al_truthy(xanIntOperandsOkP(ka, kb, isFx))) {
    return sym("int");
  } else if (((!al_truthy(isFx)) && al_truthy(xanUtdIntP(ka)) && al_truthy(xanUtdIntP(kb)))) {
    return cons(sym("utd"), sym("int"));
  } else {
    return null;
  }
}

/** Split numeric comparison branches (<, <=, >, >=, =, fx*) into true/false linear constraints, proving fixnum bounds on fx*. */
function xanVcCondCmpBrs(op, isFx, brs, tacc, facc) {
  if ((brs === null)) {
    return xanLetOk((tp(xanVcPruneStates(reverse(tacc), null)))(fp(xanVcPruneStates(reverse(facc), null))), cons(true, cons(tp, fp)));
  } else {
    const b = head(brs);
    const a = nth(0n, al_at(b, 0n));
    const v2 = nth(1n, al_at(b, 0n));
    const ka = nth(0n, al_at(b, 1n));
    const kb = nth(1n, al_at(b, 1n));
    const st0 = al_at(b, 2n);
    if ((!(al_truthy(xanIntOperandsOkP(ka, kb, isFx))))) {
      return cons(
        null,
        ("Numeric comparison '" + String(op) + "' requires int operands, got " + String(ka) + " and " + String(kb))
      );
    } else {
      return xanLetOk((sr((al_truthy(isFx) ? xanLetOk((r1(xanVcProveRange(st0, a, xanFxMin(), xanFxMax(), (String(op) + " lhs fixnum"))))(), xanVcProveRange(r1, v2, xanFxMin(), xanFxMax(), (String(op) + " rhs fixnum"))) : (al_truthy(xanUtdP(ka)) ? xanStEvent(st0, sym("int"), [a]) : (al_truthy(xanUtdP(kb)) ? xanStEvent(st0, sym("int"), [v2]) : cons(true, st0))))))(), (() => {
        const st = sr;
        const dAb = xanLinSub(xanLinVar(a), xanLinVar(v2));
        const dBa = xanLinSub(xanLinVar(v2), xanLinVar(a));
        if ((al_eq(op, sym("<")) || al_eq(op, sym("fx<")))) {
          return xanVcCondCmpBrs(op, isFx, tail(brs), cons(xanStAddLe(st, xanLinAdd(dAb, xanLinConst(1n))), tacc), cons(xanStAddLe(st, dBa), facc));
        } else if ((al_eq(op, sym("<=")) || al_eq(op, sym("fx<=")))) {
          return xanVcCondCmpBrs(op, isFx, tail(brs), cons(xanStAddLe(st, dAb), tacc), cons(xanStAddLe(st, xanLinAdd(dBa, xanLinConst(1n))), facc));
        } else if ((al_eq(op, sym(">")) || al_eq(op, sym("fx>")))) {
          return xanVcCondCmpBrs(op, isFx, tail(brs), cons(xanStAddLe(st, xanLinAdd(dBa, xanLinConst(1n))), tacc), cons(xanStAddLe(st, dAb), facc));
        } else if ((al_eq(op, sym(">=")) || al_eq(op, sym("fx>=")))) {
          return xanVcCondCmpBrs(op, isFx, tail(brs), cons(xanStAddLe(st, dBa), tacc), cons(xanStAddLe(st, xanLinAdd(dAb, xanLinConst(1n))), facc));
        } else {
          return xanVcCondCmpBrs(op, isFx, tail(brs), cons(xanStAddTeq(st, a, v2), tacc), cons(
            xanStAddLe(st, xanLinAdd(dBa, xanLinConst(1n))),
            cons(xanStAddLe(st, xanLinAdd(dAb, xanLinConst(1n))), facc)
          ));
        }
      })());
    }
  }
}

/** Coinductive check: does kind k have exact mathematical equality (no IEEE-754 floats or untyped containers)? */
function xanKindListDecidableEqP(ks, smap, dmap, seen) {
  if ((ks === null)) {
    return true;
  } else if (al_truthy(xanKindDecidableEqP(head(ks), smap, dmap, seen))) {
    return xanKindListDecidableEqP(tail(ks), smap, dmap, seen);
  } else {
    return null;
  }
}

/** Coinductively check that every field of every variant of an ADT supports exact mathematical equality. */
function xanDataVariantsDecidableEqP(vs, tpBind, smap, dmap, seen) {
  if ((vs === null)) {
    return true;
  } else {
    const fkr = xanVcFieldKinds(tail(head(vs)), smap, dmap, tpBind, null);
    if ((al_truthy(head(fkr)) && al_truthy(xanKindListDecidableEqP(tail(fkr), smap, dmap, seen)))) {
      return xanDataVariantsDecidableEqP(tail(vs), tpBind, smap, dmap, seen);
    } else {
      return null;
    }
  }
}

/** Coinductively decide whether a semantic kind has exact equality (forbidding IEEE-754 floats and untyped containers). */
function xanKindDecidableEqP(k, smap, dmap, seen) {
  if ((al_eq(k, sym("int")) ||
    al_eq(k, sym("bool")) ||
    al_eq(k, sym("null")) ||
    al_eq(k, sym("str")) ||
    al_eq(k, sym("sym")) ||
    al_eq(k, sym("empty-list")) ||
    al_eq(k, sym("i64vec")) ||
    al_eq(k, sym("i32vec")) ||
    al_eq(k, sym("u8vec")))) {
    return true;
  } else if ((al_eq(k, sym("float")) ||
    al_eq(k, sym("f32vec")) ||
    al_eq(k, sym("f64vec")) ||
    al_eq(k, sym("vec")) ||
    al_eq(k, sym("map")) ||
    al_eq(k, sym("list")))) {
    return null;
  } else if ((pairp(k) && al_eq(head(k), sym("list")))) {
    return xanKindDecidableEqP(tail(k), smap, dmap, seen);
  } else if ((pairp(k) && al_eq(head(k), sym("opt")))) {
    return xanKindDecidableEqP(tail(k), smap, dmap, seen);
  } else if ((pairp(k) && al_eq(head(k), sym("union")))) {
    return xanKindListDecidableEqP(tail(k), smap, dmap, seen);
  } else if ((pairp(k) && al_eq(head(k), sym("pair")))) {
    return (
      al_truthy(xanKindDecidableEqP(head(tail(k)), smap, dmap, seen))
        ? xanKindDecidableEqP(tail(tail(k)), smap, dmap, seen)
        : null
    );
  } else if ((pairp(k) && (al_eq(head(k), sym("tuple")) || al_eq(head(k), sym("values"))))) {
    return xanKindListDecidableEqP(tail(k), smap, dmap, seen);
  } else if ((pairp(k) && al_eq(head(k), sym("struct")))) {
    const key = String(k);
    if (seen.has(key)) {
      return true;
    } else if ((!smap.has(head(tail(k))))) {
      return null;
    } else {
      const srec = smap.get(head(tail(k)));
      const tpBind = xanBindTparams(al_at(srec, 0n), tail(tail(k)), new Map());
      const fkr = xanVcFieldKinds(al_at(srec, 1n), smap, dmap, tpBind, null);
      return (
        al_truthy(head(fkr))
          ? xanKindListDecidableEqP(tail(fkr), smap, dmap, mapPut(seen, key, true))
          : null
      );
    }
  } else if ((pairp(k) && al_eq(head(k), sym("data")))) {
    const key = String(k);
    if (seen.has(key)) {
      return true;
    } else if ((!dmap.has(head(tail(k))))) {
      return null;
    } else {
      const drec = dmap.get(head(tail(k)));
      const tpBind = xanBindTparams(al_at(drec, 0n), tail(tail(k)), new Map());
      return xanDataVariantsDecidableEqP(al_at(drec, 1n), tpBind, smap, dmap, mapPut(seen, key, true));
    }
  } else {
    return null;
  }
}

/**
 * May runtime `equal` on validated values of kind k be modelled as term equality? Only for scalars: elements,
 * fields and payloads are never checked (NaN, floats, forged slots), so structural equal can be non-reflexive.
 */
function xanKindRuntimeEqualP(k) {
  return (
    al_eq(k, sym("int")) ||
    (
      al_eq(k, sym("bool")) ||
      (
        al_eq(k, sym("str")) ||
        (
          al_eq(k, sym("sym")) ||
          (
            al_eq(k, sym("empty-list")) ||
            (al_eq(k, sym("i64vec")) || (al_eq(k, sym("i32vec")) || al_eq(k, sym("u8vec"))))
          )
        )
      )
    )
  );
}

/** Split (equal a b) branches into equality and disequality states, failing closed on floats or mismatched types. */
function xanVcCondEqualBrs(brs, genv, tacc, facc) {
  if ((brs === null)) {
    return xanLetOk((tp(xanVcPruneStates(reverse(tacc), null)))(fp(xanVcPruneStates(reverse(facc), null))), cons(true, cons(tp, fp)));
  } else {
    const b = head(brs);
    const a = nth(0n, al_at(b, 0n));
    const v2 = nth(1n, al_at(b, 0n));
    const ka = nth(0n, al_at(b, 1n));
    const kb = nth(1n, al_at(b, 1n));
    const st = al_at(b, 2n);
    if ((al_truthy(xanUtdP(ka)) || al_truthy(xanUtdP(kb)))) {
      return cons(
        null,
        ("equal is unmodeled on an unvalidated value (container element, ADT payload, generic field or bool): " + String(ka) + " / " + String(kb))
      );
    } else if (((al_eq(ka, sym("bool")) || al_eq(ka, sym("null"))) &&
      (al_eq(kb, sym("bool")) || al_eq(kb, sym("null"))))) {
      return xanVcCondEqualBrs(tail(brs), genv, cons(xanStAddTeq(st, a, v2), tacc), cons(xanStAddTne(st, a, v2), facc));
    } else if ((!(al_truthy(xanKindCompatP(ka, kb)) || al_truthy(xanKindCompatP(kb, ka))))) {
      return cons(null, ("equal requires matching types, got " + String(ka) + " and " + String(kb)));
    } else if ((!((al_eq(ka, sym("empty-list")) && al_truthy(xanListKindP(kb))) ||
      (al_eq(kb, sym("empty-list")) && al_truthy(xanListKindP(ka))) ||
      (al_truthy(xanKindRuntimeEqualP(ka)) && al_truthy(xanKindRuntimeEqualP(kb)))))) {
      return cons(
        null,
        ("equal is unmodeled on float/container/struct/ADT type: " + String(ka) + " / " + String(kb))
      );
    } else if (al_eq(ka, sym("int"))) {
      const dAb = xanLinSub(xanLinVar(a), xanLinVar(v2));
      const dBa = xanLinSub(xanLinVar(v2), xanLinVar(a));
      return xanVcCondEqualBrs(tail(brs), genv, cons(xanStAddTeq(st, a, v2), tacc), cons(
        xanStAddLe(st, xanLinAdd(dBa, xanLinConst(1n))),
        cons(xanStAddLe(st, xanLinAdd(dAb, xanLinConst(1n))), facc)
      ));
    } else {
      return xanVcCondEqualBrs(tail(brs), genv, cons(xanStAddTeq(st, a, v2), tacc), cons(xanStAddTne(st, a, v2), facc));
    }
  }
}

/** Split (eq a b) branches safely on proven 61-bit fixnums, booleans, and symbols, rejecting heap/BigInt eq. */
function xanVcCondEqBrs(brs, tacc, facc) {
  if ((brs === null)) {
    return xanLetOk((tp(xanVcPruneStates(reverse(tacc), null)))(fp(xanVcPruneStates(reverse(facc), null))), cons(true, cons(tp, fp)));
  } else {
    const b = head(brs);
    const a = nth(0n, al_at(b, 0n));
    const v2 = nth(1n, al_at(b, 0n));
    const ka = nth(0n, al_at(b, 1n));
    const kb = nth(1n, al_at(b, 1n));
    const st0 = al_at(b, 2n);
    if ((al_eq(ka, sym("int")) && al_eq(kb, sym("int")))) {
      return xanLetOk((r1(xanVcProveRange(st0, a, xanFxMin(), xanFxMax(), "eq lhs fixnum")))(r2(xanVcProveRange(r1, v2, xanFxMin(), xanFxMax(), "eq rhs fixnum"))), (() => {
        const st = r2;
        const dAb = xanLinSub(xanLinVar(a), xanLinVar(v2));
        const dBa = xanLinSub(xanLinVar(v2), xanLinVar(a));
        return xanVcCondEqBrs(tail(brs), cons(xanStAddTeq(st, a, v2), tacc), cons(
          xanStAddLe(st, xanLinAdd(dBa, xanLinConst(1n))),
          cons(xanStAddLe(st, xanLinAdd(dAb, xanLinConst(1n))), facc)
        ));
      })());
    } else if ((((al_eq(ka, sym("bool")) || al_eq(ka, sym("null"))) &&
        (al_eq(kb, sym("bool")) || al_eq(kb, sym("null")))) ||
      (al_eq(ka, sym("sym")) && al_eq(kb, sym("sym"))))) {
      return xanVcCondEqBrs(tail(brs), cons(xanStAddTeq(st0, a, v2), tacc), cons(xanStAddTne(st0, a, v2), facc));
    } else {
      return cons(
        null,
        ("eq is unmodeled/unsafe on heap or mismatched types: " + String(ka) + ", " + String(kb))
      );
    }
  }
}

/** Return true if every member kind in a list is a validated non-null kind. */
function xanAllNonnullValidatedP(ks) {
  if ((ks === null)) {
    return true;
  } else if (al_truthy(xanNonnullValidatedKindP(head(ks)))) {
    return xanAllNonnullValidatedP(tail(ks));
  } else {
    return null;
  }
}

/** Return true if a validated kind can never hold runtime nil (so (null x) is always false). */
function xanNonnullValidatedKindP(k) {
  if ((al_eq(k, sym("int")) ||
    al_eq(k, sym("float")) ||
    al_eq(k, sym("str")) ||
    al_eq(k, sym("sym")) ||
    al_eq(k, sym("slice")) ||
    al_eq(k, sym("pid")) ||
    al_eq(k, sym("i64vec")) ||
    al_eq(k, sym("i32vec")) ||
    al_eq(k, sym("u8vec")) ||
    al_eq(k, sym("f32vec")) ||
    al_eq(k, sym("f64vec")) ||
    al_eq(k, sym("vec")) ||
    al_eq(k, sym("pvec")) ||
    al_eq(k, sym("map")) ||
    al_eq(k, sym("pair")) ||
    al_eq(k, sym("fn")))) {
    return true;
  } else if (pairp(k)) {
    const tag = head(k);
    return (
      al_eq(tag, sym("vec"))
        ? true
        : (
          al_eq(tag, sym("pvec"))
            ? true
            : (
              al_eq(tag, sym("map"))
                ? true
                : (
                  al_eq(tag, sym("pair"))
                    ? true
                    : (
                      al_eq(tag, sym("pid"))
                        ? true
                        : (
                          al_eq(tag, sym("fn"))
                            ? true
                            : (
                              al_eq(tag, sym("fn-eff"))
                                ? true
                                : (
                                  al_eq(tag, sym("tuple"))
                                    ? true
                                    : (
                                      al_eq(tag, sym("struct"))
                                        ? true
                                        : (
                                          al_eq(tag, sym("data"))
                                            ? true
                                            : (al_eq(tag, sym("union")) ? xanAllNonnullValidatedP(tail(k)) : null)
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

/** Recognize the 1-argument runtime type-discriminating predicates modeled for union and optional narrowing. */
function xanTypePredOpP(op) {
  switch (op) {
    case sym("stringp"):
    {
      return true;
    }
    case sym("numberp"):
    {
      return true;
    }
    case sym("f64p"):
    {
      return true;
    }
    case sym("symbolp"):
    {
      return true;
    }
    case sym("pidp"):
    {
      return true;
    }
    case sym("slicep"):
    {
      return true;
    }
    case sym("mapp"):
    {
      return true;
    }
    case sym("functionp"):
    {
      return true;
    }
    case sym("vecp"):
    {
      return true;
    }
    case sym("pvecp"):
    {
      return true;
    }
    case sym("i64-vecp"):
    {
      return true;
    }
    case sym("i32-vecp"):
    {
      return true;
    }
    case sym("u8-vecp"):
    {
      return true;
    }
    case sym("f32-vecp"):
    {
      return true;
    }
    case sym("f64-vecp"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Recognize any 1-argument narrowing predicate (null, pairp, or a runtime type predicate). */
function xanNarrowPredOpP(op) {
  return (al_eq(op, sym("null")) ? true : (al_eq(op, sym("pairp")) ? true : xanTypePredOpP(op)));
}

/** Classify whether runtime predicate op holds on an atomic (non-opt, non-union) kind k: 'yes (always), 'no (never), or 'maybe. */
function xanPredKindMatch(op, k) {
  if ((al_eq(k, sym("any")) || (pairp(k) && al_eq(head(k), sym("tparam"))))) {
    return sym("maybe");
  } else if (al_eq(op, sym("null"))) {
    if ((al_eq(k, sym("null")) || al_eq(k, sym("empty-list")))) {
      return sym("yes");
    } else if ((al_eq(k, sym("bool")) || al_truthy(xanListKindP(k)))) {
      return sym("maybe");
    } else {
      return sym("no");
    }
  } else if (al_eq(op, sym("pairp"))) {
    if ((al_eq(k, sym("pair")) || (pairp(k) && al_eq(head(k), sym("pair"))))) {
      return sym("yes");
    } else if ((al_eq(k, sym("list")) || (pairp(k) && al_eq(head(k), sym("list"))))) {
      return sym("maybe");
    } else {
      return sym("no");
    }
  } else if (al_eq(op, sym("stringp"))) {
    if (al_eq(k, sym("str"))) {
      return sym("yes");
    } else {
      return sym("no");
    }
  } else if (al_eq(op, sym("numberp"))) {
    if (al_eq(k, sym("int"))) {
      return sym("yes");
    } else {
      return sym("no");
    }
  } else if (al_eq(op, sym("f64p"))) {
    if (al_eq(k, sym("float"))) {
      return sym("yes");
    } else {
      return sym("no");
    }
  } else if (al_eq(op, sym("symbolp"))) {
    if (al_eq(k, sym("sym"))) {
      return sym("yes");
    } else if (al_eq(k, sym("bool"))) {
      return sym("maybe");
    } else {
      return sym("no");
    }
  } else if (al_eq(op, sym("pidp"))) {
    if (al_truthy(xanPidKindP(k))) {
      return sym("yes");
    } else {
      return sym("no");
    }
  } else if (al_eq(op, sym("slicep"))) {
    if (al_eq(k, sym("slice"))) {
      return sym("yes");
    } else {
      return sym("no");
    }
  } else if (al_eq(op, sym("mapp"))) {
    if ((al_eq(k, sym("map")) || (pairp(k) && al_eq(head(k), sym("map"))))) {
      return sym("yes");
    } else {
      return sym("no");
    }
  } else if (al_eq(op, sym("functionp"))) {
    if ((al_eq(k, sym("fn")) ||
      (pairp(k) && (al_eq(head(k), sym("fn")) || al_eq(head(k), sym("fn-eff")))))) {
      return sym("yes");
    } else {
      return sym("no");
    }
  } else if (al_eq(op, sym("i64-vecp"))) {
    if (al_eq(k, sym("i64vec"))) {
      return sym("yes");
    } else {
      return sym("no");
    }
  } else if (al_eq(op, sym("i32-vecp"))) {
    if (al_eq(k, sym("i32vec"))) {
      return sym("yes");
    } else {
      return sym("no");
    }
  } else if (al_eq(op, sym("u8-vecp"))) {
    if (al_eq(k, sym("u8vec"))) {
      return sym("yes");
    } else {
      return sym("no");
    }
  } else if (al_eq(op, sym("f32-vecp"))) {
    if (al_eq(k, sym("f32vec"))) {
      return sym("yes");
    } else {
      return sym("no");
    }
  } else if (al_eq(op, sym("f64-vecp"))) {
    if (al_eq(k, sym("f64vec"))) {
      return sym("yes");
    } else {
      return sym("no");
    }
  } else if (al_eq(op, sym("pvecp"))) {
    if ((al_eq(k, sym("pvec")) || (pairp(k) && al_eq(head(k), sym("pvec"))))) {
      return sym("yes");
    } else if ((al_truthy(xanVecKindP(k)) || al_truthy(xanTupleKindP(k)))) {
      return sym("maybe");
    } else {
      return sym("no");
    }
  } else if (al_eq(op, sym("vecp"))) {
    if ((al_truthy(xanVecKindP(k)) ||
      al_truthy(xanTupleKindP(k)) ||
      al_eq(k, sym("pvec")) ||
      (pairp(k) && al_eq(head(k), sym("pvec"))) ||
      (pairp(k) && (al_eq(head(k), sym("struct")) || al_eq(head(k), sym("data")))))) {
      return sym("yes");
    } else {
      return sym("no");
    }
  } else {
    return sym("maybe");
  }
}

/** Expand a validated kind (including opt and union) into its flat list of atomic member kinds (with 'null for opt). */
function xanKindAtomicMembers(k) {
  if (al_truthy(xanOptKindP(k))) {
    return cons(sym("null"), xanKindAtomicMembers(tail(k)));
  } else if (al_truthy(xanUnionKindP(k))) {
    return tail(k);
  } else {
    return [k];
  }
}

/** Filter atomic member kinds according to predicate op and branch polarity (t keeps 'yes/'maybe; nil keeps 'no/'maybe). */
function xanFilterPredMembers(op, polarity, ms, acc) {
  if ((ms === null)) {
    return reverse(acc);
  } else {
    const m = head(ms);
    const r = xanPredKindMatch(op, m);
    const keep = (al_truthy(polarity) ? al_bool((!(al_eq(r, sym("no"))))) : al_bool((!(al_eq(r, sym("yes"))))));
    return xanFilterPredMembers(op, polarity, tail(ms), (al_truthy(keep) ? cons(m, acc) : acc));
  }
}

/** Compute the narrowed semantic kind for a stripped kind k under (op x) = polarity, or nil if that branch is empty. */
function xanNarrowKindByPred(op, polarity, k) {
  const kept = xanFilterPredMembers(op, polarity, xanKindAtomicMembers(k), null);
  if ((kept === null)) {
    return null;
  } else {
    return xanMakeUnionKind(kept);
  }
}

/** Return the unique disjoint runtime type-tag ID (1..16) for a pairwise-exclusive predicate, or nil for pvecp. */
function xanPredDisjointTag(op) {
  switch (op) {
    case sym("numberp"):
    {
      return 1n;
    }
    case sym("stringp"):
    {
      return 2n;
    }
    case sym("symbolp"):
    {
      return 3n;
    }
    case sym("f64p"):
    {
      return 4n;
    }
    case sym("pidp"):
    {
      return 5n;
    }
    case sym("slicep"):
    {
      return 6n;
    }
    case sym("mapp"):
    {
      return 7n;
    }
    case sym("functionp"):
    {
      return 8n;
    }
    case sym("i64-vecp"):
    {
      return 9n;
    }
    case sym("i32-vecp"):
    {
      return 10n;
    }
    case sym("u8-vecp"):
    {
      return 11n;
    }
    case sym("f32-vecp"):
    {
      return 12n;
    }
    case sym("f64-vecp"):
    {
      return 13n;
    }
    case sym("null"):
    {
      return 14n;
    }
    case sym("pairp"):
    {
      return 15n;
    }
    case sym("vecp"):
    {
      return 16n;
    }
    default:
    {
      return null;
    }
  }
}

/** Return the unique disjoint runtime type-tag ID (1..16) guaranteed for every value of validated kind k, or nil. */
function xanKindDisjointTag(k) {
  if (al_eq(k, sym("int"))) {
    return 1n;
  } else if (al_eq(k, sym("str"))) {
    return 2n;
  } else if (al_eq(k, sym("sym"))) {
    return 3n;
  } else if (al_eq(k, sym("float"))) {
    return 4n;
  } else if (al_truthy(xanPidKindP(k))) {
    return 5n;
  } else if (al_eq(k, sym("slice"))) {
    return 6n;
  } else if ((al_eq(k, sym("map")) || (pairp(k) && al_eq(head(k), sym("map"))))) {
    return 7n;
  } else if ((al_eq(k, sym("fn")) ||
    (pairp(k) && (al_eq(head(k), sym("fn")) || al_eq(head(k), sym("fn-eff")))))) {
    return 8n;
  } else if (al_eq(k, sym("i64vec"))) {
    return 9n;
  } else if (al_eq(k, sym("i32vec"))) {
    return 10n;
  } else if (al_eq(k, sym("u8vec"))) {
    return 11n;
  } else if (al_eq(k, sym("f32vec"))) {
    return 12n;
  } else if (al_eq(k, sym("f64vec"))) {
    return 13n;
  } else if ((al_eq(k, sym("null")) || al_eq(k, sym("empty-list")))) {
    return 14n;
  } else if ((al_eq(k, sym("pair")) || (pairp(k) && al_eq(head(k), sym("pair"))))) {
    return 15n;
  } else if ((al_truthy(xanVecKindP(k)) ||
    al_truthy(xanTupleKindP(k)) ||
    al_eq(k, sym("pvec")) ||
    (pairp(k) && al_eq(head(k), sym("pvec"))) ||
    (pairp(k) && (al_eq(head(k), sym("struct")) || al_eq(head(k), sym("data")))))) {
    return 16n;
  } else {
    return null;
  }
}

/** Record val-tag(root-vid) = tag-num in both LIA and CC tables for kernel-certified predicate disjointness. */
function xanStAssertValTagEq(st, rootVid, tagNum) {
  const tr = xanStApp(st, "val-tag", sym("val-tag"), [rootVid], sym("int"));
  const tid = head(tr);
  const cr = xanStIntConst(tail(tr), tagNum);
  const cid = head(cr);
  const s1 = xanStAddTeq(tail(cr), tid, cid);
  return xanStAddEqInt(s1, xanLinAdd(xanLinVar(tid), xanLinConst((0n - tagNum))));
}

/** Record val-tag(root-vid) != tag-num in CC without introducing extra linear branch splits. */
function xanStAssertValTagNe(st, rootVid, tagNum) {
  const tr = xanStApp(st, "val-tag", sym("val-tag"), [rootVid], sym("int"));
  const tid = head(tr);
  const cr = xanStIntConst(tail(tr), tagNum);
  return xanStAddTne(tail(cr), tid, head(cr));
}

/** Build one true-state and false-state pair for a 1-arg predicate on (vid, k, st), respecting utd non-pruning. */
function xanVcSplitTypePredOne(op, vid, k, st) {
  const rootVid = xanVcNarrowRootVid(vid, al_at(st, 1n));
  const ar = xanStApp(st, ("pred:" + String(op)), cons(sym("pred"), op), [rootVid], sym("bool"));
  const pid = head(ar);
  const s1 = tail(ar);
  const dtag = xanPredDisjointTag(op);
  const tBase = (() => {
    const stT = xanStAddTne(s1, pid, xanStFalseId());
    if ((dtag === null)) {
      return stT;
    } else {
      return xanStAssertValTagEq(stT, rootVid, dtag);
    }
  })();
  const fBase = (() => {
    const stF = xanStAddTeq(s1, pid, xanStFalseId());
    if ((dtag === null)) {
      return stF;
    } else {
      return xanStAssertValTagNe(stF, rootVid, dtag);
    }
  })();
  if (al_truthy(xanUtdP(k))) {
    return cons([tBase], [fBase]);
  } else {
    const posK = xanNarrowKindByPred(op, true, k);
    const negK = xanNarrowKindByPred(op, null, k);
    const ptag = ((posK === null) ? null : xanKindDisjointTag(posK));
    const ntag = ((negK === null) ? null : xanKindDisjointTag(negK));
    const tSt = (((posK === null) || (ptag === null)) ? tBase : xanStAssertValTagEq(tBase, rootVid, ptag));
    const fSt = (((negK === null) || (ntag === null)) ? fBase : xanStAssertValTagEq(fBase, rootVid, ntag));
    if ((posK === null)) {
      return cons(null, [fSt]);
    } else if ((negK === null)) {
      return cons([tSt], null);
    } else {
      return cons([tSt], [fSt]);
    }
  }
}

/**
 * Split 1-arg type-predicate branches (stringp, numberp, symbolp, pidp, vecp, etc.) into true/false states;
 * unvalidated (utd) operands never prune branches as dead so unverified container elements cannot prove false VCs.
 */
function xanVcCondTypePred(op, brs, tacc, facc) {
  if ((brs === null)) {
    return xanLetOk((tp(xanVcPruneStates(reverse(tacc), null)))(fp(xanVcPruneStates(reverse(facc), null))), cons(true, cons(tp, fp)));
  } else {
    const b = head(brs);
    const vid = al_at(b, 0n);
    const k = al_at(b, 1n);
    const st = al_at(b, 2n);
    if (al_truthy(xanValuesKindP(xanStripUtd(k)))) {
      return cons(null, (String(op) + " cannot take multi-value (values ...) operand"));
    } else {
      const sp = xanVcSplitTypePredOne(op, vid, k, st);
      return xanVcCondTypePred(op, tail(brs), xanRevAppend(head(sp), tacc), xanRevAppend(tail(sp), facc));
    }
  }
}

/** Split (null x) and (pairp x) branches using exact list-length, nullable (? T), union (or ...), or bool nil constraints. */
function xanVcCondListPred(op, brs, tacc, facc) {
  if ((brs === null)) {
    return xanLetOk((tp(xanVcPruneStates(reverse(tacc), null)))(fp(xanVcPruneStates(reverse(facc), null))), cons(true, cons(tp, fp)));
  } else {
    const b = head(brs);
    const vid = al_at(b, 0n);
    const k = al_at(b, 1n);
    const st = al_at(b, 2n);
    if ((al_eq(op, sym("null")) && al_eq(k, sym("null")))) {
      return xanVcCondListPred(op, tail(brs), cons(st, tacc), facc);
    } else if ((al_eq(op, sym("pairp")) && al_eq(k, sym("null")))) {
      return xanVcCondListPred(op, tail(brs), tacc, cons(st, facc));
    } else if ((al_eq(op, sym("null")) && al_truthy(xanBoolishKindP(k)))) {
      return xanVcCondListPred(op, tail(brs), cons(xanStAddTeq(st, vid, xanStFalseId()), tacc), cons(xanStAddTne(st, vid, xanStFalseId()), facc));
    } else if ((al_eq(op, sym("null")) &&
      (al_truthy(xanOptKindP(k)) || (al_truthy(xanUtdP(k)) && al_truthy(xanOptKindP(tail(k))))))) {
      const bk = xanStripUtd(k);
      const nlr = xanStLit(st, null, bk);
      const nid = head(nlr);
      const s1 = tail(nlr);
      return xanVcCondListPred(op, tail(brs), cons(xanStAddTeq(s1, vid, nid), tacc), cons(xanStAddTne(s1, vid, nid), facc));
    } else if ((al_eq(op, sym("null")) && al_truthy(xanNonnullValidatedKindP(k)))) {
      return xanVcCondListPred(op, tail(brs), tacc, cons(st, facc));
    } else if (al_truthy(xanListKindP(k))) {
      const lr = xanStVlen(st, vid);
      const lid = head(lr);
      const s1 = tail(lr);
      const eq0 = xanStAddEqInt(s1, xanLinVar(lid));
      const ge1 = xanStAddLe(s1, xanLinAdd(xanLinVarC(lid, -1n), xanLinConst(1n)));
      if (al_eq(op, sym("null"))) {
        return xanVcCondListPred(op, tail(brs), cons(eq0, tacc), cons(ge1, facc));
      } else {
        return xanVcCondListPred(op, tail(brs), cons(ge1, tacc), cons(eq0, facc));
      }
    } else if ((al_truthy(xanUnionKindP(xanStripUtd(k))) ||
      (al_eq(op, sym("pairp")) &&
        (al_truthy(xanOptKindP(xanStripUtd(k))) || al_truthy(xanNonnullValidatedKindP(xanStripUtd(k))))))) {
      const sp = xanVcSplitTypePredOne(op, vid, k, st);
      return xanVcCondListPred(op, tail(brs), xanRevAppend(head(sp), tacc), xanRevAppend(tail(sp), facc));
    } else {
      return cons(
        null,
        (String(op) + " requires list, union, or nullable operand in verified contract, got " + String(k))
      );
    }
  }
}

/** Evaluate let / par-let / let* bindings -> (cons t (list (cons new-env st))) | (cons nil err) */
function xanVcEvalLetBinds(binds, outerEnv, ests, seqP, genv) {
  if ((binds === null)) {
    return cons(true, ests);
  } else {
    const b = head(binds);
    const lp = xanLetLhsParts(head(b));
    const nm = head(lp);
    const ty = tail(lp);
    const want = (al_truthy(ty) ? xanTypeKind(ty, xanGeSmap(genv), xanGeDmap(genv), xanGeTparams(genv)) : null);
    const rhs = head(tail(b));
    return xanLetOk((_ty(
      ((al_truthy(ty) &&
        al_truthy(xanTypeMentionsFutureP(ty, xanGeSmap(genv), xanGeDmap(genv), new Map()))) ? cons(
        null,
        ("Verification error in let binding " + String(nm) + ": future / (future T) is impure concurrency and fails closed")
      ) : ((al_truthy(ty) && (want === null)) ? xanErrCat("Unsupported typed let binding: ", String(nm)) : cons(true, null)))
    ))(r(xanVcEvalOneBind(nm, rhs, want, outerEnv, ests, seqP, genv, null))), (
      (xanProperListLen(r) > 128n)
        ? cons(null, "Verification failed: branch explosion limit (128) exceeded in let")
        : xanVcEvalLetBinds(tail(binds), outerEnv, r, seqP, genv)
    ));
  }
}

/** Symbolically evaluate one let/let* /par-let binding RHS across active (env . state) pairs and bind its result. */
function xanVcEvalOneBind(nm, rhs, want, outerEnv, ests, seqP, genv, acc) {
  if ((ests === null)) {
    return cons(true, reverse(acc));
  } else {
    const es = head(ests);
    const curEnv = head(es);
    const st = tail(es);
    const evalEnv = (al_truthy(seqP) ? curEnv : outerEnv);
    return xanLetOk((er(xanVcEval(rhs, evalEnv, st, genv, (al_eq(want, sym("any")) ? null : want))))(
      _ty(xanVcCheckLetKinds(nm, want, er)),
      nacc(xanVcBindResults(nm, curEnv, er, acc))
    ), xanVcEvalOneBind(nm, rhs, want, outerEnv, tail(ests), seqP, genv, nacc));
  }
}

/** Check all RHS exit kinds without granting runtime validation that a let annotation does not perform. */
function xanVcCheckLetKinds(nm, want, brs) {
  if (((want === null) || al_eq(want, sym("any")) || (brs === null))) {
    return cons(true, null);
  } else {
    const got = xanStripUtd(al_at(head(brs), 1n));
    if ((al_truthy(xanKindCompatP(got, want)) || (pairp(got) && al_eq(head(got), want)))) {
      return xanVcCheckLetKinds(nm, want, tail(brs));
    } else {
      return cons(
        null,
        ("Type mismatch in let binding " + String(nm) + ": expected " + String(want) + ", got " + String(got))
      );
    }
  }
}

/** Extend a lexical symbolic environment with a newly bound variable across all result branches, rejecting multi-value (values ...). */
function xanVcBindResults(nm, baseEnv, brs, acc) {
  if ((brs === null)) {
    return cons(true, acc);
  } else {
    const b = head(brs);
    if (al_truthy(xanValuesKindP(al_at(b, 1n)))) {
      return cons(
        null,
        ("Multi-value (values ...) cannot be bound in let/let*/par-let for '" + String(nm) + "' (use bind/mv-let)")
      );
    } else {
      return xanVcBindResults(nm, baseEnv, tail(brs), cons(cons(mapPut(baseEnv, nm, cons(al_at(b, 0n), al_at(b, 1n))), al_at(b, 2n)), acc));
    }
  }
}

/** Evaluate progn over a list of expressions (checking safety on all non-final exprs!) */
function xanVcEvalProgn(exprs, env, st, genv, expK) {
  if ((exprs === null)) {
    return cons(null, "Empty progn");
  } else if ((tail(exprs) === null)) {
    return xanVcEval(head(exprs), env, st, genv, expK);
  } else {
    return xanLetOk((er(xanVcEval(head(exprs), env, st, genv, null)))(), xanVcEvalPrognRest(tail(exprs), env, er, genv, expK, null));
  }
}

/** Continue evaluating remaining progn expressions across each branch produced by an earlier side expression. */
function xanVcEvalPrognRest(exprs, env, brs, genv, expK, acc) {
  if ((brs === null)) {
    return cons(true, reverse(acc));
  } else {
    return xanLetOk((er(xanVcEvalProgn(exprs, env, al_at(head(brs), 2n), genv, expK)))(), xanVcEvalPrognRest(exprs, env, tail(brs), genv, expK, xanRevAppend(er, acc)));
  }
}

/** Symbolically evaluate a body expression sequence across every bound (env . state) pair. */
function xanVcEvalOverEsts(body, ests, genv, expK, acc) {
  if ((ests === null)) {
    return cons(true, reverse(acc));
  } else {
    const es = head(ests);
    return xanLetOk((er(xanVcEvalProgn(body, head(es), tail(es), genv, expK)))(), xanVcEvalOverEsts(body, tail(ests), genv, expK, xanRevAppend(er, acc)));
  }
}

/** Check constant value of an integer var-id from its term/hyps (for constant divisor/mul detection) */
function xanVcKnownConst(vid, hypsLe) {
  return xanVcKnownConstLoop(vid, hypsLe, null, null);
}

/** Scan unit bounds in linear hypotheses to detect when an integer variable is pinned to an exact constant. */
function xanVcKnownConstLoop(vid, hyps, lo, hi) {
  if ((hyps === null)) {
    if (((!(lo === null)) && (!(hi === null)) && (lo === hi))) {
      return lo;
    } else {
      return null;
    }
  } else {
    const l = head(hyps);
    const cs = tail(l);
    if ((pairp(cs) && (tail(cs) === null) && (head(head(cs)) === vid))) {
      const s = tail(head(cs));
      const k = head(l);
      if ((s === -1n)) {
        return xanVcKnownConstLoop(vid, tail(hyps), (((lo === null) || (k > lo)) ? k : lo), hi);
      } else if ((s === 1n)) {
        const u = (0n - k);
        return xanVcKnownConstLoop(vid, tail(hyps), lo, (((hi === null) || (u < hi)) ? u : hi));
      } else {
        return xanVcKnownConstLoop(vid, tail(hyps), lo, hi);
      }
    } else {
      return xanVcKnownConstLoop(vid, tail(hyps), lo, hi);
    }
  }
}

/**
 * Evaluate binary arithmetic op on arg branches
 * Compute exact BigInt 2^k for constant fxshl shift multiplication.
 */
function xanPow2Loop(k, acc) {
  if ((k <= 0n)) {
    return acc;
  } else {
    return xanPow2Loop(al_wrap((k - 1n)), (acc * 2n));
  }
}

/** Prove every integer-typed argument in a call or constructor fits within its required runtime domain [lo, hi]. */
function xanVcProveIntArgsRange(aids, ks, lo, hi, st, desc) {
  if ((aids === null)) {
    return cons(true, st);
  } else {
    const aid = head(aids);
    const k = head(ks);
    if (al_eq(k, sym("int"))) {
      return xanLetOk((r(xanVcProveRange(st, aid, lo, hi, desc)))(), xanVcProveIntArgsRange(tail(aids), tail(ks), lo, hi, r, desc));
    } else {
      return xanVcProveIntArgsRange(tail(aids), tail(ks), lo, hi, st, desc);
    }
  }
}

/**
 * Discharge the i64 range of int and (? i64) boundary args: prove it for validated actuals; assume it for unvalidated
 * int args where the boundary has a runtime guard (gs flag); reject unvalidated values at (? i64) boundaries.
 */
function xanVcGuardIntArgs(aids, aks, ks, gs, lo, hi, st, desc) {
  if ((aids === null)) {
    return cons(true, st);
  } else {
    const aid = head(aids);
    const ak = head(aks);
    const k = head(ks);
    const g = head(gs);
    if (al_truthy(xanKindOptOrUnionHasIntP(k))) {
      if (al_eq(ak, sym("int"))) {
        return xanLetOk((r(xanVcProveRange(st, aid, lo, hi, desc)))(), xanVcGuardIntArgs(tail(aids), tail(aks), tail(ks), tail(gs), lo, hi, r, desc));
      } else if (al_truthy(xanUtdP(ak))) {
        return cons(null, ("Unvalidated value cannot cross " + String(k) + " boundary in " + desc));
      } else {
        return xanVcGuardIntArgs(tail(aids), tail(aks), tail(ks), tail(gs), lo, hi, st, desc);
      }
    } else if ((!(al_eq(k, sym("int"))))) {
      return xanVcGuardIntArgs(tail(aids), tail(aks), tail(ks), tail(gs), lo, hi, st, desc);
    } else if (al_truthy(xanUtdIntP(ak))) {
      return xanVcGuardIntArgs(tail(aids), tail(aks), tail(ks), tail(gs), lo, hi, ((al_truthy(g) && (xanStMode(st) === null)) ? xanStAssumeRange(st, aid, lo, hi) : st), desc);
    } else {
      return xanLetOk((r(xanVcProveRange(st, aid, lo, hi, desc)))(), xanVcGuardIntArgs(tail(aids), tail(aks), tail(ks), tail(gs), lo, hi, r, desc));
    }
  }
}

/** Symbolically evaluate exact and fixnum arithmetic (+, -, *, /, mod, fx*, fxshl), generating overflow and div!=0 VCs. */
function xanVcEvalArithOp(op, isFx, brs, acc) {
  if ((brs === null)) {
    return cons(true, reverse(acc));
  } else {
    const b = head(brs);
    const ids = al_at(b, 0n);
    const ks = al_at(b, 1n);
    const st0 = al_at(b, 2n);
    const a = nth(0n, ids);
    const v2 = nth(1n, ids);
    const ka = nth(0n, ks);
    const kb = nth(1n, ks);
    const rk = xanArithResultKind(ka, kb, isFx);
    if ((rk === null)) {
      return cons(
        null,
        ("Arithmetic op '" + String(op) + "' requires int operands, got " + String(ka) + " and " + String(kb))
      );
    } else {
      return xanLetOk((st((al_truthy(isFx) ? xanLetOk((r1(xanVcProveRange(st0, a, xanFxMin(), xanFxMax(), (String(op) + " lhs fixnum"))))(), xanVcProveRange(r1, v2, xanFxMin(), xanFxMax(), (String(op) + " rhs fixnum"))) : (al_truthy(xanUtdP(rk)) ? xanStEvent(st0, (al_eq(op, sym("mod")) ? sym("num2i") : (al_eq(op, sym("/")) ? sym("num2d") : sym("num2"))), [a, v2]) : (al_truthy(xanUtdP(ka)) ? xanStEvent(st0, sym("int"), [a]) : (al_truthy(xanUtdP(kb)) ? xanStEvent(st0, sym("int"), [v2]) : cons(true, st0)))))))(), (al_truthy(xanUtdP(rk)) ? xanLetOk((s1(
        (
          (al_eq(op, sym("/")) || al_eq(op, sym("mod")))
            ? xanVcProveNz(st, v2, (String(op) + " divisor != 0"))
            : cons(true, st)
        )
      ))(), (() => {
        const ar = xanStAllocCached(s1, ("utdarith:" + String(op) + ":" + String(a) + ":" + String(v2)), [sym("var"), "__utd_arith", sym("int")]);
        const s2 = xanStAddEvFact(tail(ar), sym("deriv"), [head(ar), a, v2]);
        return xanVcEvalArithOp(op, isFx, tail(brs), cons([head(ar), rk, s2], acc));
      })()) : ((al_eq(op, sym("+")) || al_eq(op, sym("fx+"))) ? (() => {
        const ar = xanStAllocFresh(st, [sym("var"), "__add", sym("int")]);
        const rid = head(ar);
        const s1 = xanStAddEqInt(tail(ar), xanLinSub(xanLinVar(rid), xanLinAdd(xanLinVar(a), xanLinVar(v2))));
        return xanLetOk((sr1(
          (
            al_truthy(isFx)
              ? xanVcProveRange(s1, rid, xanFxMin(), xanFxMax(), "fx+ result fixnum")
              : cons(true, s1)
          )
        ))(), xanVcEvalArithOp(op, isFx, tail(brs), cons([rid, rk, sr1], acc)));
      })() : ((al_eq(op, sym("-")) || al_eq(op, sym("fx-"))) ? (() => {
        const ar = xanStAllocFresh(st, [sym("var"), "__sub", sym("int")]);
        const rid = head(ar);
        const s1 = xanStAddEqInt(tail(ar), xanLinSub(xanLinVar(rid), xanLinSub(xanLinVar(a), xanLinVar(v2))));
        return xanLetOk((sr1(
          (
            al_truthy(isFx)
              ? xanVcProveRange(s1, rid, xanFxMin(), xanFxMax(), "fx- result fixnum")
              : cons(true, s1)
          )
        ))(), xanVcEvalArithOp(op, isFx, tail(brs), cons([rid, rk, sr1], acc)));
      })() : ((al_eq(op, sym("*")) || al_eq(op, sym("fx*"))) ? (() => {
        const ca = xanVcKnownConst(a, al_at(st, 3n));
        const cb = xanVcKnownConst(v2, al_at(st, 3n));
        const resPair = ((!(ca === null)) ? (() => {
          const ar = xanStAllocFresh(st, [sym("var"), "__mulc", sym("int")]);
          const rid = head(ar);
          const s1 = xanStAddEqInt(tail(ar), xanLinSub(xanLinVar(rid), xanLinVarC(v2, ca)));
          return cons(rid, s1);
        })() : ((!(cb === null)) ? (() => {
          const ar = xanStAllocFresh(st, [sym("var"), "__mulc", sym("int")]);
          const rid = head(ar);
          const s1 = xanStAddEqInt(tail(ar), xanLinSub(xanLinVar(rid), xanLinVarC(a, cb)));
          return cons(rid, s1);
        })() : (() => {
          const k = ("mul:" + String(a) + ":" + String(v2));
          return xanStAllocCached(st, k, [sym("mul"), a, v2]);
        })()));
        const rid = head(resPair);
        const s1 = tail(resPair);
        return xanLetOk((sr1(
          (
            al_truthy(isFx)
              ? xanVcProveRange(s1, rid, xanFxMin(), xanFxMax(), "fx* result fixnum")
              : cons(true, s1)
          )
        ))(), xanVcEvalArithOp(op, isFx, tail(brs), cons([rid, rk, sr1], acc)));
      })() : ((al_eq(op, sym("/")) ||
        al_eq(op, sym("mod")) ||
        al_eq(op, sym("fx/")) ||
        al_eq(op, sym("fxmod"))) ? xanLetOk((s1(xanVcProveNz(st, v2, (String(op) + " divisor != 0"))))(), (() => {
        const cd = xanVcKnownConst(v2, al_at(s1, 3n));
        const isDiv = (al_eq(op, sym("/")) || al_eq(op, sym("fx/")));
        const pair = (
          ((!(cd === null)) && (!(cd === 0n)))
            ? (() => {
              const qr = xanStAllocCached(s1, ("fdivc:" + String(a) + ":" + String(cd)), [sym("fdiv-c"), a, cd]);
              const qid = head(qr);
              const s2 = tail(qr);
              if (al_truthy(isDiv)) {
                return cons(qid, s2);
              } else {
                return xanStAllocCached(s2, ("fmodc:" + String(a) + ":" + String(cd)), [sym("fmod-c"), a, cd]);
              }
            })()
            : (() => {
              const qr = xanStAllocCached(s1, ("fdiv:" + String(a) + ":" + String(v2)), [sym("fdiv"), a, v2]);
              const qid = head(qr);
              const rr = xanStAllocCached(tail(qr), ("fmod:" + String(a) + ":" + String(v2)), [sym("fmod"), a, v2]);
              const rid = head(rr);
              const pr = xanStAllocCached(tail(rr), ("mul:" + String(qid) + ":" + String(v2)), [sym("mul"), qid, v2]);
              return cons((al_truthy(isDiv) ? qid : rid), tail(pr));
            })()
        );
        const rid = head(pair);
        const s2 = tail(pair);
        return xanLetOk((sr1(
          (
            al_truthy(isFx)
              ? xanVcProveRange(s2, rid, xanFxMin(), xanFxMax(), (String(op) + " result fixnum"))
              : cons(true, s2)
          )
        ))(), xanVcEvalArithOp(op, isFx, tail(brs), cons([rid, rk, sr1], acc)));
      })()) : (al_eq(op, sym("fxshl")) ? (() => {
        const ck = xanVcKnownConst(v2, al_at(st, 3n));
        if (((ck === null) || (ck < 0n) || (ck > 60n))) {
          return cons(null, "fxshl requires provably constant shift count in 0..60");
        } else {
          const mult = xanPow2Loop(ck, 1n);
          const ar = xanStAllocFresh(st, [sym("var"), "__fxshl", sym("int")]);
          const rid = head(ar);
          const s1 = xanStAddEqInt(tail(ar), xanLinSub(xanLinVar(rid), xanLinVarC(a, mult)));
          return xanLetOk((sr1(xanVcProveRange(s1, rid, xanFxMin(), xanFxMax(), "fxshl result fixnum")))(), xanVcEvalArithOp(op, isFx, tail(brs), cons([rid, rk, sr1], acc)));
        }
      })() : cons(null, ("Unsupported arithmetic op: " + String(op))))))))));
    }
  }
}

/**
 * Evaluate typed vector operations with FULL runtime bounds, cap & domain safety VCs
 * Return the runtime maximum allocation length cap for a typed vector kind.
 */
function xanVcVecCapFor(vt) {
  switch (vt) {
    case sym("i64vec"):
    {
      return xanI64vecCap();
    }
    case sym("i32vec"):
    {
      return xanI32vecCap();
    }
    case sym("u8vec"):
    {
      return xanU8vecCap();
    }
    case sym("f32vec"):
    {
      return xanF32vecCap();
    }
    case sym("f64vec"):
    {
      return xanI64vecCap();
    }
    default:
    {
      return 0n;
    }
  }
}

/** Prove a vector element value fits within the domain of i64-vec, i32-vec, u8-vec, or f32-vec. */
function xanVcProveVecElemRange(st, vt, valId, valK) {
  if (al_eq(vt, sym("i64vec"))) {
    if ((!(al_eq(valK, sym("int"))))) {
      return cons(null, "i64-vec element must be int");
    } else {
      return xanVcProveRange(st, valId, xanI64RawMin(), xanI64RawMax(), "i64-vec element i64");
    }
  } else if (al_eq(vt, sym("i32vec"))) {
    if ((!(al_eq(valK, sym("int"))))) {
      return cons(null, "i32-vec element must be int");
    } else {
      return xanVcProveRange(st, valId, xanI32Min(), xanI32Max(), "i32-vec element i32");
    }
  } else if (al_eq(vt, sym("u8vec"))) {
    if ((!(al_eq(valK, sym("int"))))) {
      return cons(null, "u8-vec element must be int");
    } else {
      return xanVcProveRange(st, valId, 0n, 255n, "u8-vec element u8");
    }
  } else if (al_eq(vt, sym("f32vec"))) {
    if ((al_eq(valK, sym("float")) || al_eq(valK, sym("int")))) {
      return cons(true, st);
    } else {
      return cons(null, "f32-vec element must be float or int");
    }
  } else {
    return cons(null, "unknown vector type");
  }
}

/** Return the symbolic element kind ('float for f32-vec, 'int for integer vectors). */
function xanVcVecElemKind(vt) {
  if (al_eq(vt, sym("f32vec"))) {
    return sym("float");
  } else {
    return sym("int");
  }
}

/** Return true if every kind in a non-empty list is equal to the first element's kind. */
function xanAllKindsEqualLoop(k0, ks) {
  if ((ks === null)) {
    return true;
  } else if (al_equal(k0, head(ks))) {
    return xanAllKindsEqualLoop(k0, tail(ks));
  } else {
    return null;
  }
}

/** Return true if a non-empty tuple element-kind list is homogeneous. */
function xanAllKindsEqualP(ks) {
  return (pairp(ks) ? xanAllKindsEqualLoop(head(ks), tail(ks)) : null);
}

/** Symbolically evaluate typed vector ops, tuple vec-len/vec-ref, and len/length, discharging bounds, cap, and domain VCs. */
function xanVcEvalVecOp(op, brs, acc) {
  if ((brs === null)) {
    return cons(true, reverse(acc));
  } else {
    const b = head(brs);
    const ids = al_at(b, 0n);
    const ks = al_at(b, 1n);
    const st = al_at(b, 2n);
    const nargs = xanProperListLen(ids);
    if ((al_eq(op, sym("i64-vec-len")) ||
      al_eq(op, sym("i32-vec-len")) ||
      al_eq(op, sym("u8-vec-len")) ||
      al_eq(op, sym("f32-vec-len")))) {
      const want = (() => {
        switch (op) {
          case sym("i64-vec-len"):
          {
            return sym("i64vec");
          }
          case sym("i32-vec-len"):
          {
            return sym("i32vec");
          }
          case sym("u8-vec-len"):
          {
            return sym("u8vec");
          }
          default:
          {
            return sym("f32vec");
          }
        }
      })();
      if ((!((nargs === 1n) && al_eq(nth(0n, ks), want)))) {
        return cons(null, (String(op) + " requires 1 arg of type " + String(want)));
      } else {
        const lr = xanStVlen(st, nth(0n, ids));
        return xanVcEvalVecOp(op, tail(brs), cons([head(lr), sym("int"), tail(lr)], acc));
      }
    } else if (al_eq(op, sym("vec-len"))) {
      if ((!(nargs === 1n))) {
        return cons(null, "vec-len requires 1 arg");
      } else {
        const k0 = nth(0n, ks);
        const v0 = nth(0n, ids);
        if (al_truthy(xanTupleKindP(k0))) {
          const s1 = xanStAssumeTupleLen(st, v0, k0);
          const lr = xanStVlen(s1, v0);
          return xanVcEvalVecOp(op, tail(brs), cons([head(lr), sym("int"), tail(lr)], acc));
        } else if (al_truthy(xanVecKindP(k0))) {
          const lr = xanStVlen(st, v0);
          return xanVcEvalVecOp(op, tail(brs), cons([head(lr), sym("int"), tail(lr)], acc));
        } else {
          return xanErrCat("vec-len unsupported on type ", String(k0));
        }
      }
    } else if (al_eq(op, sym("vec-ref"))) {
      if ((!(nargs === 2n))) {
        return cons(null, "vec-ref requires 2 args");
      } else {
        const k0 = nth(0n, ks);
        const k1 = nth(1n, ks);
        const vId = nth(0n, ids);
        const iId = nth(1n, ids);
        if ((!(al_eq(k1, sym("int"))))) {
          return cons(null, ("vec-ref requires int index, got " + String(k1)));
        } else if (al_truthy(xanTupleKindP(k0))) {
          const elemKs = tail(k0);
          const tn = xanProperListLen(elemKs);
          const s1 = xanStAssumeTupleLen(st, vId, k0);
          const lr = xanStVlen(s1, vId);
          const lid = head(lr);
          const s1b = tail(lr);
          const c = xanVcKnownConst(iId, al_at(s1b, 3n));
          if ((!(c === null))) {
            if (((c < 0n) || (c >= tn))) {
              return cons(
                null,
                ("vec-ref tuple index " + String(c) + " out of bounds for tuple of length " + String(tn))
              );
            } else {
              return xanLetOk((r1(xanVcProveLe(s1b, xanLinVarC(iId, -1n), "vec-ref tuple index >= 0")))(r2(xanVcProveLe(r1, xanLinAdd(xanLinSub(xanLinVar(iId), xanLinVar(lid)), xanLinConst(1n)), "vec-ref tuple index < len"))), (() => {
                const ek = nth(c, elemKs);
                const vd = (al_at(r2, 1n)).get(vId);
                if ((al_eq(al_at(vd, 0n), sym("app")) &&
                  al_eq(al_at(vd, 1n), sym("tuple")) &&
                  (c < xanProperListLen(al_at(vd, 2n))))) {
                  return xanVcEvalVecOp(op, tail(brs), cons([nth(c, al_at(vd, 2n)), ek, r2], acc));
                } else {
                  const ar = xanStApp(r2, ("tup-ref:" + String(c)), cons(sym("tup-ref"), c), [vId], ek);
                  return xanVcEvalVecOp(op, tail(brs), cons([head(ar), xanUtdKind(ek), tail(ar)], acc));
                }
              })());
            }
          } else if ((!al_truthy(xanAllKindsEqualP(elemKs)))) {
            return cons(null, "vec-ref on heterogeneous tuple requires a provably constant index");
          } else {
            return xanLetOk((r1(xanVcProveLe(s1b, xanLinVarC(iId, -1n), "vec-ref tuple index >= 0")))(r2(xanVcProveLe(r1, xanLinAdd(xanLinSub(xanLinVar(iId), xanLinVar(lid)), xanLinConst(1n)), "vec-ref tuple index < len"))), (() => {
              const ek = head(elemKs);
              const ar = xanStApp(r2, "vref:tuple", cons(sym("vref"), sym("tuple")), [vId, iId], ek);
              return xanVcEvalVecOp(op, tail(brs), cons([head(ar), xanUtdKind(ek), tail(ar)], acc));
            })());
          }
        } else if ((pairp(k0) && al_eq(head(k0), sym("vec")))) {
          const ek = tail(k0);
          const lr = xanStVlen(st, vId);
          const lid = head(lr);
          const s1 = tail(lr);
          return xanLetOk((r1(xanVcProveLe(s1, xanLinVarC(iId, -1n), "vec-ref index >= 0")))(r2(xanVcProveLe(r1, xanLinAdd(xanLinSub(xanLinVar(iId), xanLinVar(lid)), xanLinConst(1n)), "vec-ref index < len"))), (() => {
            const ar = xanStApp(r2, "vref:vec", cons(sym("vref"), sym("vec")), [vId, iId], ek);
            return xanVcEvalVecOp(op, tail(brs), cons([head(ar), xanUtdKind(ek), tail(ar)], acc));
          })());
        } else {
          return cons(null, ("vec-ref requires tuple or parameterized (vec T), got " + String(k0)));
        }
      }
    } else if (al_eq(op, sym("len"))) {
      if ((!(nargs === 1n))) {
        return cons(null, "len requires 1 arg");
      } else {
        const k0 = nth(0n, ks);
        const v0 = nth(0n, ids);
        if (al_truthy(xanTupleKindP(k0))) {
          const s1 = xanStAssumeTupleLen(st, v0, k0);
          const lr = xanStVlen(s1, v0);
          return xanVcEvalVecOp(op, tail(brs), cons([head(lr), sym("int"), tail(lr)], acc));
        } else if ((al_eq(k0, sym("i64vec")) ||
          al_eq(k0, sym("i32vec")) ||
          al_eq(k0, sym("u8vec")) ||
          al_eq(k0, sym("f32vec")) ||
          al_eq(k0, sym("f64vec")) ||
          al_eq(k0, sym("str")) ||
          al_truthy(xanVecKindP(k0)) ||
          al_truthy(xanListKindP(k0)))) {
          const lr = xanStVlen(st, v0);
          return xanVcEvalVecOp(op, tail(brs), cons([head(lr), sym("int"), tail(lr)], acc));
        } else {
          return xanErrCat("len unsupported on type ", String(k0));
        }
      }
    } else if (al_eq(op, sym("length"))) {
      if ((!(nargs === 1n))) {
        return cons(null, "length requires 1 arg");
      } else {
        const k0 = nth(0n, ks);
        const v0 = nth(0n, ids);
        if (al_truthy(xanTupleKindP(k0))) {
          const s1 = xanStAssumeTupleLen(st, v0, k0);
          const lr = xanStVlen(s1, v0);
          return xanVcEvalVecOp(op, tail(brs), cons([head(lr), sym("int"), tail(lr)], acc));
        } else if ((al_eq(k0, sym("str")) || al_truthy(xanVecKindP(k0)) || al_truthy(xanListKindP(k0)))) {
          const lr = xanStVlen(st, v0);
          return xanVcEvalVecOp(op, tail(brs), cons([head(lr), sym("int"), tail(lr)], acc));
        } else {
          return cons(null, ("length unsupported on typed vector/type " + String(k0) + " (use len)"));
        }
      }
    } else if ((al_eq(op, sym("i64-vec-make")) ||
      al_eq(op, sym("i32-vec-make")) ||
      al_eq(op, sym("u8-vec-make")) ||
      al_eq(op, sym("f32-vec-make")))) {
      if ((!(nargs === 2n))) {
        return xanErrCat(String(op), " requires 2 args");
      } else {
        const vt = (() => {
          switch (op) {
            case sym("i64-vec-make"):
            {
              return sym("i64vec");
            }
            case sym("i32-vec-make"):
            {
              return sym("i32vec");
            }
            case sym("u8-vec-make"):
            {
              return sym("u8vec");
            }
            default:
            {
              return sym("f32vec");
            }
          }
        })();
        const nId = nth(0n, ids);
        const vId = nth(1n, ids);
        if ((!(al_eq(nth(0n, ks), sym("int"))))) {
          return xanErrCat(String(op), " size must be int");
        } else {
          return xanLetOk((r1(xanVcProveRange(st, nId, 0n, xanVcVecCapFor(vt), (String(op) + " length cap"))))(r2(xanVcProveVecElemRange(r1, vt, vId, nth(1n, ks)))), (() => {
            const ar = xanStApp(r2, ("vmake:" + String(vt)), cons(sym("vmake"), vt), [nId, vId], vt);
            const vid = head(ar);
            const lr = xanStVlen(tail(ar), vid);
            const s3 = xanStAddEqInt(tail(lr), xanLinSub(xanLinVar(head(lr)), xanLinVar(nId)));
            return xanVcEvalVecOp(op, tail(brs), cons([vid, vt, s3], acc));
          })());
        }
      }
    } else if ((al_eq(op, sym("i64-vec-ref")) ||
      al_eq(op, sym("i32-vec-ref")) ||
      al_eq(op, sym("u8-vec-ref")) ||
      al_eq(op, sym("f32-vec-ref")))) {
      if ((!(nargs === 2n))) {
        return xanErrCat(String(op), " requires 2 args");
      } else {
        const vt = (() => {
          switch (op) {
            case sym("i64-vec-ref"):
            {
              return sym("i64vec");
            }
            case sym("i32-vec-ref"):
            {
              return sym("i32vec");
            }
            case sym("u8-vec-ref"):
            {
              return sym("u8vec");
            }
            default:
            {
              return sym("f32vec");
            }
          }
        })();
        const vId = nth(0n, ids);
        const iId = nth(1n, ids);
        if ((!(al_eq(nth(0n, ks), vt) && al_eq(nth(1n, ks), sym("int"))))) {
          return xanErrCat(String(op), " type mismatch");
        } else {
          const lr = xanStVlen(st, vId);
          const lid = head(lr);
          const s1 = tail(lr);
          return xanLetOk((r1(xanVcProveLe(s1, xanLinVarC(iId, -1n), (String(op) + " index >= 0"))))(r2(xanVcProveLe(r1, xanLinAdd(xanLinSub(xanLinVar(iId), xanLinVar(lid)), xanLinConst(1n)), (String(op) + " index < len")))), (() => {
            const ek = xanVcVecElemKind(vt);
            const ar = xanStApp(r2, ("vref:" + String(vt)), cons(sym("vref"), vt), [vId, iId], ek);
            const rid = head(ar);
            const s2 = tail(ar);
            const s3 = (al_eq(vt, sym("u8vec")) ? xanStAddLe(xanStAddLe(s2, xanLinVarC(rid, -1n)), xanLinAdd(xanLinVar(rid), xanLinConst(-255n))) : (al_eq(vt, sym("i32vec")) ? xanStAddLe(xanStAddLe(s2, xanLinAdd(xanLinVarC(rid, -1n), xanLinConst(xanI32Min()))), xanLinAdd(xanLinVar(rid), xanLinConst((0n - xanI32Max())))) : (al_eq(vt, sym("i64vec")) ? xanStAssumeRange(s2, rid, xanI64RawMin(), xanI64RawMax()) : s2)));
            return xanVcEvalVecOp(op, tail(brs), cons([rid, ek, s3], acc));
          })());
        }
      }
    } else if ((al_eq(op, sym("i64-vec-set")) ||
      al_eq(op, sym("i32-vec-set")) ||
      al_eq(op, sym("u8-vec-set")) ||
      al_eq(op, sym("f32-vec-set")))) {
      if ((!(nargs === 3n))) {
        return xanErrCat(String(op), " requires 3 args");
      } else {
        const vt = (() => {
          switch (op) {
            case sym("i64-vec-set"):
            {
              return sym("i64vec");
            }
            case sym("i32-vec-set"):
            {
              return sym("i32vec");
            }
            case sym("u8-vec-set"):
            {
              return sym("u8vec");
            }
            default:
            {
              return sym("f32vec");
            }
          }
        })();
        const vId = nth(0n, ids);
        const iId = nth(1n, ids);
        const xId = nth(2n, ids);
        if ((!(al_eq(nth(0n, ks), vt) && al_eq(nth(1n, ks), sym("int"))))) {
          return xanErrCat(String(op), " type mismatch");
        } else {
          const lr = xanStVlen(st, vId);
          const lid = head(lr);
          const s1 = tail(lr);
          return xanLetOk((r1(xanVcProveLe(s1, xanLinVarC(iId, -1n), (String(op) + " index >= 0"))))(
            r2(xanVcProveLe(r1, xanLinAdd(xanLinSub(xanLinVar(iId), xanLinVar(lid)), xanLinConst(1n)), (String(op) + " index < len"))),
            r3(xanVcProveVecElemRange(r2, vt, xId, nth(2n, ks)))
          ), (() => {
            const ar = xanStApp(r3, ("vset:" + String(vt)), cons(sym("vset"), vt), [vId, iId, xId], vt);
            const nid = head(ar);
            const nlr = xanStVlen(tail(ar), nid);
            const s4 = xanStAddEqInt(tail(nlr), xanLinSub(xanLinVar(head(nlr)), xanLinVar(lid)));
            return xanVcEvalVecOp(op, tail(brs), cons([nid, vt, s4], acc));
          })());
        }
      }
    } else if ((al_eq(op, sym("i32-vec-add")) ||
      al_eq(op, sym("f32-vec-add")) ||
      al_eq(op, sym("i32-vec-dot")))) {
      if ((!(nargs === 2n))) {
        return xanErrCat(String(op), " requires 2 args");
      } else {
        const vt = (al_eq(op, sym("f32-vec-add")) ? sym("f32vec") : sym("i32vec"));
        const aId = nth(0n, ids);
        const bId = nth(1n, ids);
        if ((!(al_eq(nth(0n, ks), vt) && al_eq(nth(1n, ks), vt)))) {
          return xanErrCat(String(op), " type mismatch");
        } else {
          const la = xanStVlen(st, aId);
          const lb = xanStVlen(tail(la), bId);
          return xanLetOk((er(xanVcProveIntEq(tail(lb), head(la), head(lb), (String(op) + " equal lengths"))))(), (
            al_eq(op, sym("i32-vec-dot"))
              ? (() => {
                const ar = xanStApp(er, "i32dot", sym("i32dot"), [aId, bId], sym("int"));
                return xanVcEvalVecOp(op, tail(brs), cons([head(ar), sym("int"), tail(ar)], acc));
              })()
              : (() => {
                const ar = xanStApp(er, ("vadd:" + String(vt)), cons(sym("vadd"), vt), [aId, bId], vt);
                const nid = head(ar);
                const nlr = xanStVlen(tail(ar), nid);
                const s3 = xanStAddEqInt(tail(nlr), xanLinSub(xanLinVar(head(nlr)), xanLinVar(head(la))));
                return xanVcEvalVecOp(op, tail(brs), cons([nid, vt, s3], acc));
              })()
          ));
        }
      }
    } else if (al_eq(op, sym("f32-vec-scale"))) {
      if ((!(nargs === 2n))) {
        return cons(null, "f32-vec-scale requires 2 args");
      } else {
        const aId = nth(0n, ids);
        const kId = nth(1n, ids);
        if ((!(al_eq(nth(0n, ks), sym("f32vec")) && al_eq(nth(1n, ks), sym("float"))))) {
          return cons(null, "f32-vec-scale type mismatch (expected f32-vec and f64)");
        } else {
          const la = xanStVlen(st, aId);
          const ar = xanStApp(tail(la), "f32scale", sym("f32scale"), [aId, kId], sym("f32vec"));
          const nid = head(ar);
          const nlr = xanStVlen(tail(ar), nid);
          const s3 = xanStAddEqInt(tail(nlr), xanLinSub(xanLinVar(head(nlr)), xanLinVar(head(la))));
          return xanVcEvalVecOp(op, tail(brs), cons([nid, sym("f32vec"), s3], acc));
        }
      }
    } else if (al_eq(op, sym("u8-vec-find"))) {
      if ((!(nargs === 3n))) {
        return cons(null, "u8-vec-find requires 3 args");
      } else {
        const vId = nth(0n, ids);
        const bId = nth(1n, ids);
        const sId = nth(2n, ids);
        if ((!(al_eq(nth(0n, ks), sym("u8vec")) &&
          al_eq(nth(1n, ks), sym("int")) &&
          al_eq(nth(2n, ks), sym("int"))))) {
          return cons(null, "u8-vec-find type mismatch");
        } else {
          const lr = xanStVlen(st, vId);
          const lid = head(lr);
          const s1 = tail(lr);
          return xanLetOk((r1(xanVcProveRange(s1, bId, 0n, 255n, "u8-vec-find byte")))(
            r2(xanVcProveLe(r1, xanLinVarC(sId, -1n), "u8-vec-find start >= 0")),
            r3(xanVcProveLe(r2, xanLinSub(xanLinVar(sId), xanLinVar(lid)), "u8-vec-find start <= len"))
          ), (() => {
            const ar = xanStApp(r3, "u8find", sym("u8find"), [vId, bId, sId], sym("int"));
            const rid = head(ar);
            const s4 = xanStAddLe(tail(ar), xanLinAdd(xanLinVarC(rid, -1n), xanLinConst(-1n)));
            const s5 = xanStAddLe(s4, xanLinAdd(xanLinSub(xanLinVar(rid), xanLinVar(lid)), xanLinConst(1n)));
            return xanVcEvalVecOp(op, tail(brs), cons([rid, sym("int"), s5], acc));
          })());
        }
      }
    } else if ((al_eq(op, sym("i64-vec-sum")) || al_eq(op, sym("i32-vec-sum")) || al_eq(op, sym("u8-vec-sum")))) {
      const want = (() => {
        switch (op) {
          case sym("i64-vec-sum"):
          {
            return sym("i64vec");
          }
          case sym("i32-vec-sum"):
          {
            return sym("i32vec");
          }
          default:
          {
            return sym("u8vec");
          }
        }
      })();
      if ((!((nargs === 1n) && al_eq(nth(0n, ks), want)))) {
        return cons(null, (String(op) + " requires 1 arg of type " + String(want)));
      } else {
        const vid = nth(0n, ids);
        const lr = xanStVlen(st, vid);
        const lid = head(lr);
        const ar = xanStApp(tail(lr), ("vsum:" + String(want)), cons(sym("vsum"), want), [vid], sym("int"));
        const rid = head(ar);
        const s0 = tail(ar);
        const s1 = (al_eq(op, sym("u8-vec-sum")) ? xanStAddLe(xanStAddLe(s0, xanLinVarC(rid, -1n)), xanLinSub(xanLinVar(rid), xanLinVarC(lid, 255n))) : (al_eq(op, sym("i32-vec-sum")) ? xanStAddLe(xanStAddLe(s0, xanLinAdd(xanLinVarC(lid, xanI32Min()), xanLinVarC(rid, -1n))), xanLinSub(xanLinVar(rid), xanLinVarC(lid, xanI32Max()))) : xanStAddLe(xanStAddLe(s0, xanLinAdd(xanLinVarC(lid, xanI64RawMin()), xanLinVarC(rid, -1n))), xanLinSub(xanLinVar(rid), xanLinVarC(lid, xanI64RawMax())))));
        return xanVcEvalVecOp(op, tail(brs), cons([rid, sym("int"), s1], acc));
      }
    } else {
      return xanErrCat("Unsupported vector op: ", String(op));
    }
  }
}

/**
 * Symbolically evaluate safe stdlib helpers (map-get-or, get-or, vec-get-or, pvec-get-or, list-head-or, try-parse-lisp),
 * checking argument types and fix61 defaults; element results are opaque terms of unvalidated (utd) kind.
 */
function xanVcEvalSafeStdlib(op, brs, acc) {
  if ((brs === null)) {
    return cons(true, reverse(acc));
  } else {
    const b = head(brs);
    const ids = al_at(b, 0n);
    const ks = al_at(b, 1n);
    const st = al_at(b, 2n);
    const nargs = xanProperListLen(ids);
    if ((al_eq(op, sym("map-get-or")) || al_eq(op, sym("get-or")))) {
      if ((!(nargs === 3n))) {
        return xanErrCat(String(op), " requires 3 args");
      } else {
        const mk = nth(0n, ks);
        const kk = nth(1n, ks);
        const dk = nth(2n, ks);
        if ((!(pairp(mk) && al_eq(head(mk), sym("map")) && pairp(tail(mk))))) {
          return xanErrCat(String(op), " requires parameterized (map K V) container");
        } else {
          const expKk = head(tail(mk));
          const expVk = tail(tail(mk));
          if ((!(al_truthy(xanKindCompatP(kk, expKk)) && al_truthy(xanKindCompatP(dk, expVk))))) {
            return xanErrCat(String(op), " key/default type mismatch");
          } else {
            return xanLetOk((s1(
              (
                (al_eq(dk, sym("int")) &&
                  (al_eq(expVk, sym("int")) || al_truthy(xanKindOptOrUnionHasIntP(expVk))))
                  ? xanVcProveRange(st, nth(2n, ids), xanFxMin(), xanFxMax(), (String(op) + " default fix61"))
                  : cons(true, st)
              )
            ))(), (() => {
              const ar = xanStApp(s1, "map-get-or", sym("map-get-or"), ids, expVk);
              const rid = head(ar);
              return xanVcEvalSafeStdlib(op, tail(brs), cons([rid, xanUtdKind(expVk), tail(ar)], acc));
            })());
          }
        }
      }
    } else if (al_eq(op, sym("vec-get-or"))) {
      if ((!(nargs === 3n))) {
        return cons(null, "vec-get-or requires 3 args");
      } else {
        const vk = nth(0n, ks);
        const ik = nth(1n, ks);
        const dk = nth(2n, ks);
        if ((!(pairp(vk) && al_eq(head(vk), sym("vec")) && al_eq(ik, sym("int"))))) {
          return cons(null, "vec-get-or requires parameterized (vec T) and i64 index");
        } else {
          const ek = tail(vk);
          if ((!(al_truthy(xanKindCompatP(dk, ek))))) {
            return cons(null, "vec-get-or default type mismatch");
          } else {
            return xanLetOk((s1(
              (
                (al_eq(dk, sym("int")) && (al_eq(ek, sym("int")) || al_truthy(xanKindOptOrUnionHasIntP(ek))))
                  ? xanVcProveRange(st, nth(2n, ids), xanFxMin(), xanFxMax(), "vec-get-or default fix61")
                  : cons(true, st)
              )
            ))(), (() => {
              const ar = xanStApp(s1, "vec-get-or", sym("vec-get-or"), ids, ek);
              const rid = head(ar);
              return xanVcEvalSafeStdlib(op, tail(brs), cons([rid, xanUtdKind(ek), tail(ar)], acc));
            })());
          }
        }
      }
    } else if (al_eq(op, sym("pvec-get-or"))) {
      if ((!(nargs === 3n))) {
        return cons(null, "pvec-get-or requires 3 args");
      } else {
        const pvk = nth(0n, ks);
        const ik = nth(1n, ks);
        const dk = nth(2n, ks);
        if ((!(pairp(pvk) && al_eq(head(pvk), sym("pvec")) && al_eq(ik, sym("int"))))) {
          return cons(null, "pvec-get-or requires parameterized (pvec T) and i64 index");
        } else {
          const ek = tail(pvk);
          if ((!(al_truthy(xanKindCompatP(dk, ek))))) {
            return cons(null, "pvec-get-or default type mismatch");
          } else {
            return xanLetOk((s1(
              (
                (al_eq(dk, sym("int")) && (al_eq(ek, sym("int")) || al_truthy(xanKindOptOrUnionHasIntP(ek))))
                  ? xanVcProveRange(st, nth(2n, ids), xanFxMin(), xanFxMax(), "pvec-get-or default fix61")
                  : cons(true, st)
              )
            ))(), (() => {
              const ar = xanStApp(s1, "pvec-get-or", sym("pvec-get-or"), ids, ek);
              const rid = head(ar);
              return xanVcEvalSafeStdlib(op, tail(brs), cons([rid, xanUtdKind(ek), tail(ar)], acc));
            })());
          }
        }
      }
    } else if (al_eq(op, sym("list-head-or"))) {
      if ((!(nargs === 2n))) {
        return cons(null, "list-head-or requires 2 args");
      } else {
        const lk = nth(0n, ks);
        const dk = nth(1n, ks);
        if (al_eq(lk, sym("empty-list"))) {
          return xanVcEvalSafeStdlib(op, tail(brs), cons([nth(1n, ids), dk, st], acc));
        } else if ((pairp(lk) && al_eq(head(lk), sym("list")))) {
          const ek = tail(lk);
          if ((!(al_truthy(xanKindCompatP(dk, ek))))) {
            return cons(null, "list-head-or default type mismatch");
          } else {
            return xanLetOk((s1(
              (
                (al_eq(dk, sym("int")) && (al_eq(ek, sym("int")) || al_truthy(xanKindOptOrUnionHasIntP(ek))))
                  ? xanVcProveRange(st, nth(1n, ids), xanFxMin(), xanFxMax(), "list-head-or default fix61")
                  : cons(true, st)
              )
            ))(), (() => {
              const ar = xanStApp(s1, "list-head-or", sym("list-head-or"), ids, ek);
              const rid = head(ar);
              return xanVcEvalSafeStdlib(op, tail(brs), cons([rid, xanUtdKind(ek), tail(ar)], acc));
            })());
          }
        } else {
          return cons(null, "list-head-or requires parameterized (list T) container");
        }
      }
    } else if (al_eq(op, sym("try-parse-lisp"))) {
      if ((!((nargs === 1n) && al_eq(nth(0n, ks), sym("str"))))) {
        return cons(null, "try-parse-lisp requires 1 str argument");
      } else {
        const ar = xanStApp(st, "try-parse-lisp", sym("try-parse-lisp"), ids, sym("vec"));
        const rid = head(ar);
        return xanVcEvalSafeStdlib(op, tail(brs), cons([rid, sym("vec"), tail(ar)], acc));
      }
    } else {
      return xanErrCat("Unsupported safe stdlib op: ", String(op));
    }
  }
}

/** Extract (ctor-name . field-ids) if a term ID directly denotes an ADT constructor application. */
function xanVcCtorInfoOf(tid, terms) {
  if ((!terms.has(tid))) {
    return null;
  } else {
    const d = terms.get(tid);
    if ((al_eq(al_at(d, 0n), sym("app")) &&
      pairp(al_at(d, 1n)) &&
      al_eq(head(al_at(d, 1n)), sym("ctor")))) {
      return cons(tail(al_at(d, 1n)), al_at(d, 2n));
    } else {
      return null;
    }
  }
}

/** Search path term-equality hypotheses to find a known ADT constructor bound to a scrutinee term. */
function xanVcFindBoundCtorLoop(sv, teqs, terms) {
  if ((teqs === null)) {
    return null;
  } else {
    const p = head(teqs);
    const other = ((head(p) === sv) ? tail(p) : ((tail(p) === sv) ? head(p) : null));
    if ((other === null)) {
      return xanVcFindBoundCtorLoop(sv, tail(teqs), terms);
    } else {
      const ci = xanVcCtorInfoOf(other, terms);
      if ((!(ci === null))) {
        return ci;
      } else {
        return xanVcFindBoundCtorLoop(sv, tail(teqs), terms);
      }
    }
  }
}

/** Return the known ADT constructor and field IDs for a scrutinee term from its descriptor or path equalities. */
function xanVcFindBoundCtor(sv, st) {
  const c0 = xanVcCtorInfoOf(sv, al_at(st, 1n));
  if ((!(c0 === null))) {
    return c0;
  } else {
    return xanVcFindBoundCtorLoop(sv, al_at(st, 4n), al_at(st, 1n));
  }
}

/** Is a match pattern catch-all-like (_, else, t, a binding variable, or an (or ...) with such an alternative)? */
function xanPatWildLikeP(pat, vmap) {
  if ((al_eq(pat, sym("_")) || al_eq(pat, sym("else")) || al_eq(pat, true))) {
    return true;
  } else if ((symbolp(pat) && (!(pat === null)))) {
    return al_bool((!(vmap.has(pat) && (al_at(vmap.get(pat), 2n) === null))));
  } else if ((pairp(pat) && al_eq(head(pat), sym("or")))) {
    return xanPatsAnyWildLikeP(tail(pat), vmap);
  } else {
    return null;
  }
}

/** Does any pattern in a list look like a catch-all (see xan-pat-wild-like-p)? */
function xanPatsAnyWildLikeP(ps, vmap) {
  if ((!pairp(ps))) {
    return null;
  } else if (al_truthy(xanPatWildLikeP(head(ps), vmap))) {
    return true;
  } else {
    return xanPatsAnyWildLikeP(tail(ps), vmap);
  }
}

/**
 * Match an arm against scrutinee (sv, sk0) -> (cons t (vec matched-env-sts fallthrough-sts)) | (cons nil err); a utd
 * scrutinee matches on its stripped kind, binders stay utd, and catch-all or t/nil arms on it fail closed.
 */
function xanVcMatchPat(pat, sv, sk0, env, st, genv, fromOr, isTop) {
  const u = xanUtdP(sk0);
  const sk = xanStripUtd(sk0);
  if ((al_truthy(u) &&
    al_truthy(isTop) &&
    pairp(sk) &&
    (al_eq(head(sk), sym("data")) || al_eq(head(sk), sym("struct"))) &&
    al_truthy(xanPatWildLikeP(pat, xanGeVmap(genv))))) {
    return cons(
      null,
      ("Catch-all match arm on an unvalidated ADT/struct value (payload, element or generic field) is unmodeled; match every constructor explicitly: " + String(sk))
    );
  } else if ((al_truthy(u) && (al_eq(pat, true) || (pat === null)))) {
    return cons(null, ("Pattern t/nil on an unvalidated value is unmodeled: " + String(sk)));
  } else if ((al_truthy(u) && (numberp(pat) || stringp(pat)))) {
    return cons(
      null,
      ("Literal pattern on an unvalidated value (payload, element or generic field) is unmodeled: " + String(sk))
    );
  } else if (al_eq(pat, sym("_"))) {
    return cons(true, [[cons(env, st)], null]);
  } else if ((symbolp(pat) && (!(pat === null)) && (!(al_eq(pat, true))))) {
    const vmap = xanGeVmap(genv);
    if ((vmap.has(pat) && (al_at(vmap.get(pat), 2n) === null))) {
      if ((!(pairp(sk) && al_eq(head(sk), sym("data")) && al_eq(head(tail(sk)), al_at(vmap.get(pat), 0n))))) {
        return cons(null, ("ADT pattern '" + String(pat) + "' does not match scrutinee type " + String(sk)));
      } else {
        const bc = xanVcFindBoundCtor(sv, st);
        if ((!(bc === null))) {
          if (al_eq(head(bc), pat)) {
            return cons(true, [[cons(env, st)], null]);
          } else {
            return cons(true, [null, [st]]);
          }
        } else {
          const cr = xanStApp(st, ("ctor:" + String(pat)), cons(sym("ctor"), pat), null, sk);
          const cid = head(cr);
          const s1 = tail(cr);
          const mSt = xanStAddTeq(s1, sv, cid);
          const fSt = xanStAddTne(s1, sv, cid);
          return xanLetOk((mp(xanVcPruneStates([mSt], null)))(fp(xanVcPruneStates([fSt], null))), cons(true, [xanVcTagEnv(env, mp, null), fp]));
        }
      }
    } else {
      return cons(true, [[cons(mapPut(env, pat, cons(sv, sk0)), st)], null]);
    }
  } else if (al_eq(pat, true)) {
    if (al_eq(sk, sym("bool"))) {
      return xanLetOk((mp(xanVcPruneStates([xanStAddTeq(st, sv, xanStTrueId())], null)))(fp(xanVcPruneStates([xanStAddTne(st, sv, xanStTrueId())], null))), cons(true, [xanVcTagEnv(env, mp, null), fp]));
    } else if ((al_truthy(isTop) && (!al_truthy(fromOr)) && pairp(sk) && al_eq(head(sk), sym("data")))) {
      return cons(true, [[cons(env, st)], null]);
    } else {
      return xanErrCat("Pattern 't' is not a valid wildcard for type ", String(sk));
    }
  } else if ((pat === null)) {
    if (al_eq(sk, sym("bool"))) {
      return xanLetOk((mp(xanVcPruneStates([xanStAddTeq(st, sv, xanStFalseId())], null)))(fp(xanVcPruneStates([xanStAddTne(st, sv, xanStFalseId())], null))), cons(true, [xanVcTagEnv(env, mp, null), fp]));
    } else if (al_truthy(xanListKindP(sk))) {
      const lr = xanStVlen(st, sv);
      const lid = head(lr);
      const s1 = tail(lr);
      return xanLetOk((mp(xanVcPruneStates([xanStAddEqInt(s1, xanLinVar(lid))], null)))(fp(xanVcPruneStates([xanStAddLe(s1, xanLinAdd(xanLinVarC(lid, -1n), xanLinConst(1n)))], null))), cons(true, [xanVcTagEnv(env, mp, null), fp]));
    } else {
      return xanErrCat("Pattern 'nil' does not match type ", String(sk));
    }
  } else if (numberp(pat)) {
    if ((!(al_eq(sk, sym("int"))))) {
      return cons(null, ("Integer pattern " + String(pat) + " does not match type " + String(sk)));
    } else {
      const mSt = xanStAddEqInt(st, xanLinAdd(xanLinVar(sv), xanLinConst((0n - pat))));
      const f1 = xanStAddLe(st, xanLinAdd(xanLinVar(sv), xanLinConst((1n + (0n - pat)))));
      const f2 = xanStAddLe(st, xanLinAdd(xanLinVarC(sv, -1n), xanLinConst((pat + 1n))));
      return xanLetOk((mp(xanVcPruneStates([mSt], null)))(fp(xanVcPruneStates([f1, f2], null))), cons(true, [xanVcTagEnv(env, mp, null), fp]));
    }
  } else if (stringp(pat)) {
    if ((!(al_eq(sk, sym("str"))))) {
      return xanErrCat("String pattern does not match type ", String(sk));
    } else {
      const lr = xanStLit(st, pat, sym("str"));
      const lid = head(lr);
      const s1 = tail(lr);
      return xanLetOk((mp(xanVcPruneStates([xanStAddTeq(s1, sv, lid)], null)))(fp(xanVcPruneStates([xanStAddTne(s1, sv, lid)], null))), cons(true, [xanVcTagEnv(env, mp, null), fp]));
    }
  } else if ((pairp(pat) && al_truthy(xanProperListP(pat)) && symbolp(head(pat)))) {
    const hd = head(pat);
    if (al_eq(hd, sym("or"))) {
      return xanVcMatchOrAlts(tail(pat), sv, sk0, env, [st], genv, null);
    } else if (xanGeVmap(genv).has(hd)) {
      const vrec = xanGeVmap(genv).get(hd);
      const dname = al_at(vrec, 0n);
      const fspecs = al_at(vrec, 2n);
      if ((!(pairp(sk) && al_eq(head(sk), sym("data")) && al_eq(head(tail(sk)), dname)))) {
        return cons(null, ("ADT pattern '" + String(hd) + "' does not match scrutinee type " + String(sk)));
      } else {
        const drec = xanGeDmap(genv).get(dname);
        const tpBind = xanBindTparams(al_at(drec, 0n), tail(tail(sk)), new Map());
        const fksR = xanVcFieldKinds(fspecs, xanGeSmap(genv), xanGeDmap(genv), tpBind, null);
        if ((head(fksR) === null)) {
          return xanErrCat("Could not resolve ADT field types for ", String(hd));
        } else {
          const fks = tail(fksR);
          const bc = xanVcFindBoundCtor(sv, st);
          if ((!(bc === null))) {
            if (al_eq(head(bc), hd)) {
              return xanVcMatchSubpats(tail(pat), tail(bc), fks, [cons(env, st)], null, genv);
            } else {
              return cons(true, [null, [st]]);
            }
          } else {
            const ar = xanVcAllocAdtFields(tail(pat), fks, st, null);
            const fids = head(ar);
            const s1 = tail(ar);
            const cr = xanStApp(s1, ("ctor:" + String(hd)), cons(sym("ctor"), hd), fids, sk);
            const cid = head(cr);
            const s2 = tail(cr);
            const srSv = xanStSizeof(s2, sv);
            const s3 = xanVcAddAdtSizeofEq(head(srSv), fids, fks, tail(srSv));
            const mSt = xanStAddTeq(s3, sv, cid);
            const fSt = xanStAddTne(s2, sv, cid);
            return xanLetOk((mp(xanVcPruneStates([mSt], null)))(fp(xanVcPruneStates([fSt], null))), xanVcMatchSubpats(tail(pat), fids, fks, xanVcTagEnv(env, mp, null), fp, genv));
          }
        }
      }
    } else {
      return xanErrCat("Unsupported match pattern: ", String(hd));
    }
  } else {
    return cons(null, "Unsupported match pattern");
  }
}

/** Pair a symbolic environment with every state in a list. */
function xanVcTagEnv(env, sts, acc) {
  if ((sts === null)) {
    return reverse(acc);
  } else {
    return xanVcTagEnv(env, tail(sts), cons(cons(env, head(sts)), acc));
  }
}

/** Resolve formal struct/ADT field type specs into concrete semantic kinds under a type-parameter binding map. */
function xanVcFieldKinds(fspecs, smap, dmap, tpBind, acc) {
  if ((fspecs === null)) {
    return cons(true, reverse(acc));
  } else {
    const k = xanTypeKind(tail(head(fspecs)), smap, dmap, tpBind);
    if ((k === null)) {
      return cons(null, null);
    } else {
      return xanVcFieldKinds(tail(fspecs), smap, dmap, tpBind, cons(k, acc));
    }
  }
}

/**
 * Allocate fresh symbolic variables for unpacked ADT constructor fields. No range is assumed: payloads are never
 * checked by `match` (a forged or generic payload may be a BigInt, float or any other value).
 */
function xanVcAllocAdtFields(pats, fks, st, acc) {
  if ((fks === null)) {
    return cons(reverse(acc), st);
  } else {
    const fk = head(fks);
    const ar = xanStAllocFresh(st, [sym("var"), "__adt_f", fk]);
    return xanVcAllocAdtFields(tail(pats), tail(fks), tail(ar), cons(head(ar), acc));
  }
}

/** Constrain sizeof(ctor) = 1 + sum(sizeof(adt_field_i)) to enable structural termination proofs. */
function xanVcAddAdtSizeofEq(svSz, fids, fks, st) {
  const r = xanVcSumAdtSizes(fids, fks, st, xanLinConst(1n));
  return xanStAddEqInt(tail(r), xanLinSub(xanLinVar(svSz), head(r)));
}

/** Sum the structural sizeof terms of all ADT-typed fields of a constructor. */
function xanVcSumAdtSizes(fids, fks, st, linAcc) {
  if ((fids === null)) {
    return cons(linAcc, st);
  } else {
    const k = head(fks);
    if ((pairp(k) && al_eq(head(k), sym("data")))) {
      const sr = xanStSizeof(st, head(fids));
      return xanVcSumAdtSizes(tail(fids), tail(fks), tail(sr), xanLinAdd(linAcc, xanLinVar(head(sr))));
    } else {
      return xanVcSumAdtSizes(tail(fids), tail(fks), st, linAcc);
    }
  }
}

/** Match constructor sub-patterns left-to-right against unpacked field IDs, collecting matched and fallthrough states. */
function xanVcMatchSubpats(pats, fids, fks, ests, fsts, genv) {
  if (((pats === null) || (ests === null))) {
    return cons(true, [ests, fsts]);
  } else {
    return xanLetOk((r(xanVcMatchSubpatOne(head(pats), head(fids), head(fks), ests, genv, null, fsts)))(), xanVcMatchSubpats(tail(pats), tail(fids), tail(fks), al_at(r, 0n), al_at(r, 1n), genv));
  }
}

/**
 * Match one constructor field pattern, expanding nested ADT fields into disjoint variants when refutable.
 * The field value is bound as unvalidated (utd): `match` never checks payload types.
 */
function xanVcMatchSubpatOne(pat, fid, fk, ests, genv, macc, facc) {
  if ((ests === null)) {
    return cons(true, [reverse(macc), facc]);
  } else {
    const es = head(ests);
    const env1 = head(es);
    const st1 = tail(es);
    const needExp = (
      pairp(fk) &&
      (
        al_eq(head(fk), sym("data")) &&
        al_bool((!(al_truthy(xanPatIrrefutableP(pat, xanGeVmap(genv))))))
      )
    );
    return xanLetOk((er((al_truthy(needExp) ? xanVcExpandAdtSts(fid, fk, [st1], genv, null) : cons(true, [st1]))))(sr(xanVcMatchArmSts(pat, fid, xanUtdKind(fk), env1, er, genv, null, null, null))), xanVcMatchSubpatOne(pat, fid, fk, tail(ests), genv, xanRevAppend(al_at(sr, 0n), macc), xanRevAppend(al_at(sr, 1n), facc)));
  }
}

/** Evaluate (or ...) pattern alternatives sequentially, threading unmatched states to subsequent alternatives. */
function xanVcMatchOrAlts(alts, sv, sk, env, remSts, genv, macc) {
  if (((alts === null) || (remSts === null))) {
    return cons(true, [reverse(macc), remSts]);
  } else {
    return xanLetOk((r(xanVcMatchOrStep(head(alts), sv, sk, env, remSts, genv, null, null)))(), xanVcMatchOrAlts(tail(alts), sv, sk, env, al_at(r, 1n), genv, xanRevAppend(al_at(r, 0n), macc)));
  }
}

/** Match one (or ...) alternative pattern across all remaining unmatched states. */
function xanVcMatchOrStep(pat, sv, sk, env, sts, genv, macc, facc) {
  if ((sts === null)) {
    return cons(true, [reverse(macc), reverse(facc)]);
  } else {
    return xanLetOk((r(xanVcMatchPat(pat, sv, sk, env, head(sts), genv, true, null)))(), xanVcMatchOrStep(pat, sv, sk, env, tail(sts), genv, xanRevAppend(al_at(r, 0n), macc), xanRevAppend(al_at(r, 1n), facc)));
  }
}

/** Expand a data-typed value sv into disjoint variant states so nested ADT matches close cleanly! */
function xanVcExpandAdtVariants(vlist, sv, sk, tpBind, st, genv, acc) {
  if ((vlist === null)) {
    return xanVcPruneStates(reverse(acc), null);
  } else {
    const v = head(vlist);
    const vn = head(v);
    const fspecs = tail(v);
    const fkr = xanVcFieldKinds(fspecs, xanGeSmap(genv), xanGeDmap(genv), tpBind, null);
    if ((head(fkr) === null)) {
      return xanErrCat("Could not resolve ADT variant field types for ", String(vn));
    } else {
      const fks = tail(fkr);
      const ar = xanVcAllocAdtFields(fspecs, fks, st, null);
      const fids = head(ar);
      const s1 = tail(ar);
      const cr = xanStApp(s1, ("ctor:" + String(vn)), cons(sym("ctor"), vn), fids, sk);
      const cid = head(cr);
      const s2 = tail(cr);
      const srSv = xanStSizeof(s2, sv);
      const s3 = xanVcAddAdtSizeofEq(head(srSv), fids, fks, tail(srSv));
      const s4 = xanStAddTeq(s3, sv, cid);
      return xanVcExpandAdtVariants(tail(vlist), sv, sk, tpBind, st, genv, cons(s4, acc));
    }
  }
}

/** Expand every unexpanded ADT scrutinee state into disjoint variant cases before matching. */
function xanVcExpandAdtSts(sv, sk, sts, genv, acc) {
  if ((sts === null)) {
    return cons(true, reverse(acc));
  } else {
    const st = head(sts);
    if ((pairp(sk) &&
      al_eq(head(sk), sym("data")) &&
      xanGeDmap(genv).has(head(tail(sk))) &&
      (xanVcFindBoundCtor(sv, st) === null))) {
      const drec = xanGeDmap(genv).get(head(tail(sk)));
      const tpBind = xanBindTparams(al_at(drec, 0n), tail(tail(sk)), new Map());
      return xanLetOk((er(xanVcExpandAdtVariants(al_at(drec, 1n), sv, sk, tpBind, st, genv, null)))(), xanVcExpandAdtSts(sv, sk, tail(sts), genv, xanRevAppend(er, acc)));
    } else {
      return xanVcExpandAdtSts(sv, sk, tail(sts), genv, cons(st, acc));
    }
  }
}

/** Check if pattern `p` is a refutable ADT/struct constructor pattern (directly or inside `(or ...)`). */
function xanPatIsCtorRefutP(p, vmap, smap) {
  if ((symbolp(p) && (!(p === null)) && vmap.has(p) && (al_at(vmap.get(p), 2n) === null))) {
    return true;
  } else if ((pairp(p) && al_eq(head(p), sym("or")))) {
    return xanPatsAnyCtorRefutP(tail(p), vmap, smap);
  } else if ((pairp(p) && symbolp(head(p)) && (vmap.has(head(p)) || smap.has(head(p))))) {
    return true;
  } else {
    return null;
  }
}

/** True iff any pattern in `ps` is a refutable ADT/struct constructor pattern. */
function xanPatsAnyCtorRefutP(ps, vmap, smap) {
  if ((!pairp(ps))) {
    return null;
  } else if (al_truthy(xanPatIsCtorRefutP(head(ps), vmap, smap))) {
    return true;
  } else {
    return xanPatsAnyCtorRefutP(tail(ps), vmap, smap);
  }
}

/** Pre-scan nested constructor sub-patterns inside `pat`, threading `marks` left-to-right across `(or ...)` alternatives. */
function xanPrescanNestedPat(pat, vmap, smap, marks) {
  if ((pairp(pat) && symbolp(head(pat)) && (vmap.has(head(pat)) || smap.has(head(pat))))) {
    return xanPrescanCtorArgs(String(head(pat)), tail(pat), 0n, vmap, smap, marks);
  } else {
    return cons(true, marks);
  }
}

/** Pre-scan one constructor argument at key `k = "ctor:idx"`, walking nested `(or ...)` alternatives sequentially. */
function xanPrescanCtorArg(k, a, vmap, smap, marks) {
  if ((pairp(a) && al_eq(head(a), sym("or")))) {
    return xanPrescanArgOr(k, tail(a), vmap, smap, marks);
  } else if ((marks.has(k) && al_truthy(xanPatWildLikeP(a, vmap)))) {
    return cons(
      null,
      "Nested catch-all sub-pattern on an unvalidated ADT/struct payload is unmodeled; match every constructor explicitly"
    );
  } else {
    return xanLetOk((m1(xanPrescanNestedPat(a, vmap, smap, marks)))(), cons(true, (al_truthy(xanPatIsCtorRefutP(a, vmap, smap)) ? mapPut(m1, k, true) : m1)));
  }
}

/** Walk alternatives of a nested `(or ...)` inside a constructor argument, updating `marks` after each alternative. */
function xanPrescanArgOr(k, alts, vmap, smap, marks) {
  if ((!pairp(alts))) {
    return cons(true, marks);
  } else {
    return xanLetOk((m1(xanPrescanCtorArg(k, head(alts), vmap, smap, marks)))(), xanPrescanArgOr(k, tail(alts), vmap, smap, m1));
  }
}

/** Walk constructor sub-patterns `args` from left to right, rejecting marked catch-alls and updating `marks`. */
function xanPrescanCtorArgs(cname, args, idx, vmap, smap, marks) {
  if ((!pairp(args))) {
    return cons(true, marks);
  } else {
    const k = (cname + (":" + String(idx)));
    return xanLetOk((m1(xanPrescanCtorArg(k, head(args), vmap, smap, marks)))(), xanPrescanCtorArgs(cname, tail(args), al_wrap((idx + 1n)), vmap, smap, m1));
  }
}

/** Pre-scan one top-level clause pattern, threading `marks` sequentially across top-level `(or ...)` alternatives. */
function xanPrescanTopPat(pat, sk, utdAdtP, vmap, smap, marks) {
  if ((pairp(pat) && al_eq(head(pat), sym("or")))) {
    return xanPrescanTopOr(tail(pat), sk, utdAdtP, vmap, smap, marks);
  } else if ((al_truthy(utdAdtP) && al_truthy(xanPatWildLikeP(pat, vmap)))) {
    return cons(
      null,
      ("Catch-all match arm on an unvalidated ADT/struct value (payload, element or generic field) is unmodeled; match every constructor explicitly: " + String(sk))
    );
  } else if (((al_len(marks) > 0n) && al_truthy(xanPatWildLikeP(pat, vmap)))) {
    return cons(
      null,
      "Catch-all match arm after a nested ADT/struct payload pattern is unmodeled (forged payload fallthrough); match every constructor explicitly"
    );
  } else {
    return xanPrescanNestedPat(pat, vmap, smap, marks);
  }
}

/** Walk top-level `(or ...)` alternatives sequentially so later catch-alls after refutable patterns fail closed. */
function xanPrescanTopOr(alts, sk, utdAdtP, vmap, smap, marks) {
  if ((!pairp(alts))) {
    return cons(true, marks);
  } else {
    return xanLetOk((m1(xanPrescanTopPat(head(alts), sk, utdAdtP, vmap, smap, marks)))(), xanPrescanTopOr(tail(alts), sk, utdAdtP, vmap, smap, m1));
  }
}

/**
 * Pre-scan ALL clauses of a match before state-reduction short-circuiting so V-05 rejects:
 * (1) any catch-all arm on an unvalidated ADT/struct scrutinee (even trailing after exhaustive constructors), and
 * (2) any catch-all arm (outer, nested, or later inside an `(or ...)`) following a refutable nested ADT/struct pattern.
 */
function xanVcPrescanMatchUtd(cls, sk, utdAdtP, vmap, smap, marks) {
  if ((cls === null)) {
    return cons(true, null);
  } else {
    const sr = xanSplitMatchClause(head(cls));
    if ((al_at(sr, 0n) === null)) {
      return cons(null, "Malformed match clause");
    } else {
      return xanLetOk((marks2(xanPrescanTopPat(al_at(sr, 1n), sk, utdAdtP, vmap, smap, marks)))(), xanVcPrescanMatchUtd(tail(cls), sk, utdAdtP, vmap, smap, marks2));
    }
  }
}

/** Match arm dispatcher across all clauses (pre-scans all arms for V-05 soundness, then expands ADT scrutinee!) */
function xanVcEvalMatchClauses(cls, sv, sk, env, sts, covAdts, genv, expK, accBrs) {
  const bk = xanStripUtd(sk);
  const utdAdtP = (
    al_truthy(xanUtdP(sk))
      ? (pairp(bk) && (al_eq(head(bk), sym("data")) || al_eq(head(bk), sym("struct"))))
      : null
  );
  const isAdt = (pairp(bk) && al_eq(head(bk), sym("data")));
  return xanLetOk((_chk(xanVcPrescanMatchUtd(cls, bk, utdAdtP, xanGeVmap(genv), xanGeSmap(genv), new Map())))(
    ests(
      (
        (al_truthy(isAdt) &&
          (!(al_truthy(xanEvCtorTermP(sv, head(sts))) && al_truthy(xanEvPatsFlatP(cls, xanGeVmap(genv))))))
          ? xanStEventList(sts, xanEvMatchKind(cls, xanGeVmap(genv), head(sts)), [sv], null)
          : cons(true, sts)
      )
    )
  ), xanLetOk((er((al_truthy(isAdt) ? xanVcExpandAdtSts(sv, bk, ests, genv, null) : cons(true, ests))))(), xanVcEvalMatchClausesLoop(cls, sv, sk, env, er, covAdts, genv, expK, accBrs)));
}

/** Record or justify one trap event on every state of a list. */
function xanStEventList(sts, kind, tids, acc) {
  if ((sts === null)) {
    return cons(true, reverse(acc));
  } else {
    return xanLetOk((s1(xanStEvent(head(sts), kind, tids)))(), xanStEventList(tail(sts), kind, tids, cons(s1, acc)));
  }
}

/**
 * Canonical arity-check shape of a match pattern: binders become `_` (they never trap), constructor heads and
 * literals stay, so matches differing only in binder names share one trap-event kind.
 */
function xanEvPatShape(pat, vmap) {
  if ((symbolp(pat) && (!(pat === null)) && (!(al_eq(pat, true))))) {
    if ((vmap.has(pat) && (al_at(vmap.get(pat), 2n) === null))) {
      return pat;
    } else {
      return sym("_");
    }
  } else if ((pairp(pat) && al_truthy(xanProperListP(pat)) && (!(al_eq(head(pat), sym("quote")))))) {
    return cons(
      head(pat),
      xanListMap(((p) => {
        return xanEvPatShape(p, vmap);
      }), tail(pat))
    );
  } else {
    return pat;
  }
}

/** Is term sv an ADT constructor application built on this path (a freshly constructed, well-formed value)? */
function xanEvCtorTermP(sv, st) {
  const d = (al_at(st, 1n)).get(sv);
  return (
    al_bool((!(d === null))) &&
    (
      al_eq(al_at(d, 0n), sym("app")) &&
      (pairp(al_at(d, 1n)) && al_eq(head(al_at(d, 1n)), sym("ctor")))
    )
  );
}

/**
 * Is a canonical pattern shape flat: a top-level constructor (or `_`) whose arguments are only `_` or literals, so
 * matching it checks just the scrutinee's own tag/arity and never inspects a payload?
 */
function xanEvPatFlatP(sh, top) {
  if (al_eq(sh, sym("_"))) {
    return true;
  } else if (((sh === null) || al_eq(sh, true) || numberp(sh) || stringp(sh))) {
    return true;
  } else if (symbolp(sh)) {
    return top;
  } else if ((al_truthy(top) && pairp(sh) && al_eq(head(sh), sym("or")))) {
    return xanListAllP(((x) => {
      return xanEvPatFlatP(x, true);
    }), tail(sh));
  } else if ((al_truthy(top) && pairp(sh) && symbolp(head(sh)) && (!(al_eq(head(sh), sym("quote")))))) {
    return xanListAllP(((x) => {
      return xanEvPatFlatP(x, null);
    }), tail(sh));
  } else {
    return null;
  }
}

/** Are all clause patterns flat (see xan-ev-pat-flat-p)? */
function xanEvPatsFlatP(cls, vmap) {
  return xanListAllP(((cl) => {
    return xanEvPatFlatP(xanEvPatShape(al_at(xanSplitMatchClause(cl), 1n), vmap), true);
  }), cls);
}

/**
 * Trap-event kind of an ADT match: the clause pattern shapes; a `:when` guard decides which later arm runs its checks,
 * so a guarded match gets a site-unique kind that no other evaluation can justify (fail closed).
 */
function xanEvMatchKind(cls, vmap, st) {
  if (al_truthy(xanListAnyP(((cl) => {
    return al_at(xanSplitMatchClause(cl), 2n);
  }), cls))) {
    return cons(sym("match-guarded"), al_at(st, 0n));
  } else {
    return cons(
      sym("match"),
      formatSexp(
        xanListMap(((cl) => {
          return xanEvPatShape(al_at(xanSplitMatchClause(cl), 1n), vmap);
        }), cls)
      )
    );
  }
}

/**
 * Retype a matched-ADT branch returning a known constructor `vn` from `(data D s1..sn)` to `exp-k = (data D t1..tn)`
 * when `vn`'s instantiated field kinds are identical under both parameter lists (e.g. `(Err e)` / `(None)` short-circuit).
 */
function xanVcRetypeCtorBrs(brs, expK, genv, acc) {
  if ((brs === null)) {
    return reverse(acc);
  } else {
    const b = head(brs);
    const rid = al_at(b, 0n);
    const rk = al_at(b, 1n);
    const st = al_at(b, 2n);
    const bk = xanStripUtd(rk);
    const ek = xanStripUtd(expK);
    const b2 = (
      (pairp(bk) &&
        al_eq(head(bk), sym("data")) &&
        pairp(ek) &&
        al_eq(head(ek), sym("data")) &&
        al_eq(head(tail(bk)), head(tail(ek))) &&
        (!(al_equal(bk, ek))))
        ? (() => {
          const ci = xanVcFindBoundCtor(rid, st);
          if ((ci === null)) {
            return b;
          } else {
            const vn = head(ci);
            const drec = xanGeDmap(genv).get(head(tail(bk)));
            const vrec = ((drec === null) ? null : assoc(vn, al_at(drec, 1n)));
            if ((vrec === null)) {
              return b;
            } else {
              const fspecs = tail(vrec);
              const tpB = xanBindTparams(al_at(drec, 0n), tail(tail(bk)), new Map());
              const tpE = xanBindTparams(al_at(drec, 0n), tail(tail(ek)), new Map());
              const fkb = xanVcFieldKinds(fspecs, xanGeSmap(genv), xanGeDmap(genv), tpB, null);
              const fke = xanVcFieldKinds(fspecs, xanGeSmap(genv), xanGeDmap(genv), tpE, null);
              if ((al_truthy(head(fkb)) && al_truthy(head(fke)) && al_equal(tail(fkb), tail(fke)))) {
                return [rid, (al_truthy(xanUtdP(rk)) ? xanUtdKind(ek) : ek), st];
              } else {
                return b;
              }
            }
          }
        })()
        : b
    );
    return xanVcRetypeCtorBrs(tail(brs), expK, genv, cons(b2, acc));
  }
}

/** Walk match clauses, evaluating :when guards and bodies on matched states and failing on reachable fallthrough. */
function xanVcEvalMatchClausesLoop(cls, sv, sk, env, sts, covAdts, genv, expK, accBrs) {
  if ((sts === null)) {
    return cons(true, reverse(accBrs));
  } else if ((cls === null)) {
    return cons(null, "Match error: reachable non-exhaustive fallthrough in verified function");
  } else {
    const sr = xanSplitMatchClause(head(cls));
    if ((al_at(sr, 0n) === null)) {
      return cons(null, "Malformed match clause");
    } else {
      const pat = al_at(sr, 1n);
      const hasg = al_at(sr, 2n);
      const guard = al_at(sr, 3n);
      const body = al_at(sr, 4n);
      return xanLetOk((mr(xanVcMatchArmSts(pat, sv, sk, env, sts, genv, true, null, null)))(), (() => {
        const mEsts = al_at(mr, 0n);
        const fSts = al_at(mr, 1n);
        return xanLetOk((gr(
          (
            al_truthy(hasg)
              ? xanVcEvalGuardEsts(guard, mEsts, genv, null, null)
              : cons(true, cons(mEsts, null))
          )
        ))(), (() => {
          const runEsts = head(gr);
          const gfailSts = tail(gr);
          return xanLetOk((br0(xanVcEvalOverEsts(body, runEsts, genv, expK, null)))(), (() => {
            const br = ((expK === null) ? br0 : xanVcRetypeCtorBrs(br0, expK, genv, null));
            const nextSts = xanAppendFast(fSts, gfailSts);
            const cv = (al_truthy(hasg) ? null : xanPatTopCtorCovered(pat, xanGeVmap(genv)));
            const ncov = ((cv === null) ? covAdts : mapPut(covAdts, cv, true));
            return xanVcEvalMatchClausesLoop(tail(cls), sv, sk, env, nextSts, ncov, genv, expK, xanRevAppend(br, accBrs));
          })());
        })());
      })());
    }
  }
}

/** Match a single clause's top-level pattern against every currently surviving fallthrough state. */
function xanVcMatchArmSts(pat, sv, sk, env, sts, genv, isTop, macc, facc) {
  if ((sts === null)) {
    return cons(true, [reverse(macc), reverse(facc)]);
  } else {
    return xanLetOk((r(xanVcMatchPat(pat, sv, sk, env, head(sts), genv, null, isTop)))(), xanVcMatchArmSts(pat, sv, sk, env, tail(sts), genv, isTop, xanRevAppend(al_at(r, 0n), macc), xanRevAppend(al_at(r, 1n), facc)));
  }
}

/** Split pattern-matched (env . state) pairs across a :when guard into guard-true and guard-false paths. */
function xanVcEvalGuardEsts(guard, ests, genv, tacc, facc) {
  if ((ests === null)) {
    return cons(true, cons(reverse(tacc), reverse(facc)));
  } else {
    const es = head(ests);
    const env1 = head(es);
    const st1 = tail(es);
    return xanLetOk((r(xanVcEvalCond(guard, env1, st1, genv)))(), xanVcEvalGuardEsts(guard, tail(ests), genv, xanRevAppend(xanVcTagEnv(env1, head(r), null), tacc), xanRevAppend(tail(r), facc)));
  }
}

/** Termination & Decreases Measure Verification on Self-Recursive Calls */
function xanVcEvalMeasureExpr(mexpr, env, st, genv) {
  return xanLetOk((er(xanVcEval(mexpr, env, st, genv, null)))(), (
    (!(xanProperListLen(er) === 1n))
      ? cons(null, "decreases measure must be deterministic (single branch)")
      : (() => {
        const b = head(er);
        const id = al_at(b, 0n);
        const k = al_at(b, 1n);
        const s1 = al_at(b, 2n);
        if (al_eq(k, sym("int"))) {
          return cons(true, cons(id, s1));
        } else if ((al_eq(k, sym("i64vec")) ||
          al_eq(k, sym("i32vec")) ||
          al_eq(k, sym("u8vec")) ||
          al_eq(k, sym("f32vec")) ||
          al_truthy(xanListKindP(k)))) {
          const lr = xanStVlen(s1, id);
          return cons(true, cons(head(lr), tail(lr)));
        } else if ((pairp(k) && al_eq(head(k), sym("data")))) {
          const sr = xanStSizeof(s1, id);
          return cons(true, cons(head(sr), tail(sr)));
        } else {
          return cons(null, ("Unsupported decreases measure type: " + String(k)));
        }
      })()
  ));
}

/** Evaluate all expressions in a (decreases ...) tuple into non-negative integer measure term IDs. */
function xanVcEvalMeasures(decs, env, st, genv, acc) {
  if ((decs === null)) {
    return cons(true, cons(reverse(acc), st));
  } else {
    return xanLetOk((r(xanVcEvalMeasureExpr(head(decs), env, st, genv)))(), xanVcEvalMeasures(tail(decs), env, tail(r), genv, cons(head(r), acc)));
  }
}

/**
 * Build lexicographic strict decrease negated states:
 * Must prove: all cur_j >= 0, all arg_j >= 0, AND (arg_0 < cur_0 \/ (arg_0 = cur_0 /\ arg_1 < cur_1) \/ ...)
 */
function xanVcProveAllNonneg(ids, st, desc) {
  if ((ids === null)) {
    return cons(true, st);
  } else {
    return xanLetOk((r(xanVcProveLe(st, xanLinVarC(head(ids), -1n), (desc + " >= 0"))))(), xanVcProveAllNonneg(tail(ids), r, desc));
  }
}

/**
 * V-06: the compiled `decreases` check traps unless every int measure is >= 0 on entry, so prove that under the
 * requires for recursive and non-recursive functions alike (list/vector lengths and ADT sizes are never negative).
 */
function xanVcProveEntryMeasures(decs, env, st, genv, nm) {
  if ((decs === null)) {
    return cons(true, st);
  } else {
    return xanLetOk((er(xanVcEval(head(decs), env, st, genv, null)))(), (
      (!(xanProperListLen(er) === 1n))
        ? cons(null, "decreases measure must be deterministic (single branch)")
        : (() => {
          const b = head(er);
          const id = al_at(b, 0n);
          const k = al_at(b, 1n);
          const s1 = al_at(b, 2n);
          if (al_eq(k, sym("int"))) {
            return xanLetOk((s2(xanVcProveLe(s1, xanLinVarC(id, -1n), ("decreases measure >= 0 on entry to " + String(nm)))))(), xanVcProveEntryMeasures(tail(decs), env, s2, genv, nm));
          } else {
            return xanVcProveEntryMeasures(tail(decs), env, s1, genv, nm);
          }
        })()
    ));
  }
}

/** Preserve updated VC and certificate counters from a sub-proof without leaking temporary path hypotheses. */
function xanStWithCounts(st, nVc, nCert) {
  return [
    al_at(st, 0n),
    al_at(st, 1n),
    al_at(st, 2n),
    al_at(st, 3n),
    al_at(st, 4n),
    al_at(st, 5n),
    nVc,
    nCert,
    xanStEvs(st),
    xanStMode(st)
  ];
}

/**
 * Lex decrease check: cur-ids and arg-ids (non-empty same length).
 * To prove (a0 < c0 \/ (a0 = c0 /\ rest)):
 * Refute (a0 > c0) AND refute (a0 = c0 /\ ~rest), NEVER leaking temporary a0 = c0 into returned state!
 */
function xanVcProveLexDec(curIds, argIds, st) {
  if ((curIds === null)) {
    return cons(null, "Verification failed: decreases measure did not strictly decrease");
  } else {
    const c0 = head(curIds);
    const a0 = head(argIds);
    return xanLetOk((st1(xanVcProveLe(st, xanLinSub(xanLinVar(a0), xanLinVar(c0)), "decreases measure <= previous")))(), (() => {
      const stEq = xanStAddEqInt(st1, xanLinSub(xanLinVar(a0), xanLinVar(c0)));
      if ((tail(curIds) === null)) {
        const dr = xanStCheckDead(stEq);
        if (al_eq(head(dr), sym("dead"))) {
          return cons(true, xanStBumpVc(st1, 1n, 1n));
        } else if (al_eq(head(dr), sym("kernel-err"))) {
          return cons(null, tail(dr));
        } else {
          return cons(null, "Verification failed: decreases measure not strictly smaller");
        }
      } else {
        return xanLetOk((r2(xanVcProveLexDec(tail(curIds), tail(argIds), stEq)))(), cons(true, xanStWithCounts(st1, al_at(r2, 6n), al_at(r2, 7n))));
      }
    })());
  }
}

/** Collect entry and recursive-call sizeof term IDs for all ADT parameters in fixed parameter order. */
function xanVcCollectAdtSizes(adtPs, argIds, st, cAcc, aAcc) {
  if ((adtPs === null)) {
    return [reverse(cAcc), reverse(aAcc), st];
  } else {
    const p = head(adtPs);
    const pidx = head(p);
    const pvid = tail(p);
    const avid = nth(pidx, argIds);
    const sr1 = xanStSizeof(st, pvid);
    const sr2 = xanStSizeof(tail(sr1), avid);
    return xanVcCollectAdtSizes(tail(adtPs), argIds, tail(sr2), cons(head(sr1), cAcc), cons(head(sr2), aAcc));
  }
}

/**
 * Structural ADT termination: FIXED global lexicographic order over (sizeof(adt_0), ..., sizeof(adt_{k-1})).
 * Every sizeof(t) >= 1 >= 0, so lex order over Nat^k is strictly well-founded across all call sites!
 */
function xanVcProveAdtDec(adtPs, argIds, st) {
  if ((adtPs === null)) {
    return cons(null, "Verification failed: recursive call requires (decreases ...) or ADT structural param");
  } else {
    const sv = xanVcCollectAdtSizes(adtPs, argIds, st, null, null);
    const cids = al_at(sv, 0n);
    const aids = al_at(sv, 1n);
    const st1 = al_at(sv, 2n);
    return xanVcProveLexDec(cids, aids, st1);
  }
}

/** Return true if any type expression in a list mentions a symbol from tps. */
function xanTypeListHasTparamP(xs, tps) {
  if ((xs === null)) {
    return null;
  } else if (al_truthy(xanTypeHasTparamP(head(xs), tps))) {
    return true;
  } else {
    return xanTypeListHasTparamP(tail(xs), tps);
  }
}

/** Return true if a type expression mentions any function type parameter from tps (recursively). */
function xanTypeHasTparamP(ty, tps) {
  if ((tps === null)) {
    return null;
  } else if (symbolp(ty)) {
    return al_bool((!(member(ty, tps) === null)));
  } else if ((pairp(ty) && al_truthy(xanProperListP(ty)) && symbolp(head(ty)))) {
    const hd = head(ty);
    const s = stringDowncase(String(head(ty)));
    if ((al_eq(hd, sym("__xan_nom")) || al_equal(s, "struct"))) {
      return null;
    } else if ((al_equal(s, "fn") &&
      ((xanProperListLen(ty) === 3n) || (xanProperListLen(ty) === 4n)) &&
      al_truthy(xanProperListP(head(tail(ty)))))) {
      return al_or(xanTypeListHasTparamP(head(tail(ty)), tps), () => xanTypeHasTparamP(nth(2n, ty), tps));
    } else {
      return xanTypeListHasTparamP(tail(ty), tps);
    }
  } else {
    return null;
  }
}

/** Apply per-slot utd wrapping to a polymorphic (values ...) return kind for slots mentioning tps. */
function xanMarkPolyRetList(rawTys, instKs, tps, acc) {
  if (((rawTys === null) || (instKs === null))) {
    return reverse(acc);
  } else {
    return xanMarkPolyRetList(tail(rawTys), tail(instKs), tps, cons(xanMarkPolyRetKind(head(rawTys), head(instKs), tps), acc));
  }
}

/** Return true if any semantic kind in a list contains an abstract (tparam . sym) kind. */
function xanKindListHasTparamP(ks) {
  if ((ks === null)) {
    return null;
  } else if (al_truthy(xanKindHasTparamP(head(ks)))) {
    return true;
  } else {
    return xanKindListHasTparamP(tail(ks));
  }
}

/** Return true if a semantic kind contains an abstract (tparam . sym) kind. */
function xanKindHasTparamP(k) {
  if ((!pairp(k))) {
    return null;
  } else if (al_eq(head(k), sym("tparam"))) {
    return true;
  } else if ((al_eq(head(k), sym("utd")) ||
    al_eq(head(k), sym("list")) ||
    al_eq(head(k), sym("vec")) ||
    al_eq(head(k), sym("pvec")) ||
    al_eq(head(k), sym("opt")) ||
    al_eq(head(k), sym("pid")))) {
    return xanKindHasTparamP(tail(k));
  } else if ((al_eq(head(k), sym("tuple")) || al_eq(head(k), sym("values")) || al_eq(head(k), sym("union")))) {
    return xanKindListHasTparamP(tail(k));
  } else if ((al_eq(head(k), sym("map")) || al_eq(head(k), sym("pair")))) {
    return al_or(xanKindHasTparamP(head(tail(k))), () => xanKindHasTparamP(tail(tail(k))));
  } else if (al_eq(head(k), sym("fn"))) {
    return al_or(xanKindListHasTparamP(head(tail(k))), () => xanKindHasTparamP(tail(tail(k))));
  } else if (al_eq(head(k), sym("fn-eff"))) {
    return al_or(xanKindListHasTparamP(head(tail(tail(k)))), () => xanKindHasTparamP(tail(tail(tail(k)))));
  } else if ((al_eq(head(k), sym("struct")) || al_eq(head(k), sym("data")))) {
    return xanKindListHasTparamP(tail(tail(k)));
  } else {
    return null;
  }
}

/** Mark instantiated return kinds (and individual (values ...) slots) mentioning unguarded type parameters as utd (C6). */
function xanMarkPolyRetKind(rawRt, instK, tps) {
  if ((tps === null)) {
    return instK;
  } else if ((al_truthy(xanValuesKindP(instK)) &&
    pairp(rawRt) &&
    symbolp(head(rawRt)) &&
    al_equal(stringDowncase(String(head(rawRt))), "values"))) {
    return cons(sym("values"), xanMarkPolyRetList(tail(rawRt), tail(instK), tps, null));
  } else if ((al_truthy(xanTypeHasTparamP(rawRt, tps)) && (!al_truthy(xanKindHasTparamP(instK))))) {
    return xanUtdKind(instK);
  } else {
    return instK;
  }
}

/**
 * Bind callee params to argument ids/kinds: a guarded scalar/non-bool/non-opt/non-tuple param (gs flag) binds an
 * unvalidated argument with the formal kind; polymorphic, bool, (? T), and tuple params keep their actual kind.
 */
function xanVcBindCallEnv(pnames, aids, aks, pks, gs, env) {
  if ((pnames === null)) {
    return env;
  } else {
    const ak = head(aks);
    const pk = head(pks);
    const bk = (
      (al_truthy(xanUtdP(ak)) &&
        al_truthy(head(gs)) &&
        (!(pk === null)) &&
        (!al_truthy(xanBoolOrOptBoolP(pk))) &&
        (!al_truthy(xanOptKindP(pk))) &&
        (!al_truthy(xanUnionKindP(pk))) &&
        (!al_truthy(xanTupleKindP(pk))))
        ? pk
        : ak
    );
    return xanVcBindCallEnv(tail(pnames), tail(aids), tail(aks), tail(pks), tail(gs), mapPut(env, head(pnames), cons(head(aids), bk)));
  }
}

/**
 * Per-parameter validation flags of a signature (xan-vc-bind-call-env, xan-vc-guard-int-args): a parameter mentioning a
 * function type parameter is never trusted as its formal kind, since its guard checks only the outer shape.
 */
function xanSigParamGuards(sig) {
  const tps = al_at(sig, 8n);
  const ptys = al_at(sig, 9n);
  if ((tps === null)) {
    return xanRepeatKind(xanProperListLen(al_at(sig, 0n)), true, null);
  } else {
    return xanListMap(((pt) => {
      return al_bool((!(al_truthy(xanTypeHasTparamP(pt, tps)))));
    }), ptys);
  }
}

/**
 * Per-parameter runtime-guard flags of a signature for xan-vc-contract-guard-check: the compiler emits an entry guard for
 * every parameter whose declared type has a checked code (xan-field-type-guarded-p mirrors xa-norm-type-in), so a
 * polymorphic `(list a)`, `(vec a)`, `(G a)`, `(tuple a i64)`, `(map k v)`, `(pair a b)` or `(fn (a) b)` parameter is
 * guarded too; only a bare type parameter, `any`, `bool` and their `(? T)` forms are not.
 */
function xanSigParamGuardedP(sig) {
  const tps = al_at(sig, 8n);
  const ptys = al_at(sig, 9n);
  if ((tps === null)) {
    return xanRepeatKind(xanProperListLen(al_at(sig, 0n)), true, null);
  } else {
    return xanListMap(((pt) => {
      return xanFieldTypeGuardedP(pt, tps);
    }), ptys);
  }
}

/** Does a signature's return type mention any function type parameter (unguarded polymorphic return, C6)? */
function xanSigRetBareTparamP(sig) {
  return xanTypeHasTparamP(al_at(sig, 10n), al_at(sig, 8n));
}

/** Trap-event kind of a runtime return/field guard check: fix61 for i64, else the guarded kind's printed form. */
function xanEvGuardKind(k) {
  if (al_eq(k, sym("int"))) {
    return sym("fix");
  } else {
    return cons(sym("ret"), formatSexp(k));
  }
}

/**
 * Apply an inlined callee's runtime return guard to its result branches: an unvalidated result of a guarded concrete
 * non-values/non-bool/non-opt/non-tuple kind is validated by the return guard (a trap event); unguarded, values, bool,
 * (? T) and tuple results, and every result inside a contract (mode 'off, where no guard runs), stay utd.
 */
function xanVcGuardRetBrs(brs, retK, guarded, acc) {
  if ((brs === null)) {
    return cons(true, reverse(acc));
  } else {
    const b = head(brs);
    const k = al_at(b, 1n);
    const effRet = xanUnwrapSingleVal(retK);
    if ((al_truthy(guarded) &&
      (!al_truthy(xanValuesKindP(retK))) &&
      al_truthy(xanUtdP(k)) &&
      (!(al_eq(xanStMode(al_at(b, 2n)), sym("off")))) &&
      (!al_truthy(xanBoolOrOptBoolP(effRet))) &&
      (!al_truthy(xanOptKindP(effRet))) &&
      (!al_truthy(xanUnionKindP(effRet))) &&
      (!al_truthy(xanTupleKindP(effRet))) &&
      al_truthy(xanKindCompatP(tail(k), effRet)))) {
      return xanLetOk((se(xanStEvent(al_at(b, 2n), xanEvGuardKind(effRet), [al_at(b, 0n)])))(), xanVcGuardRetBrs(tail(brs), retK, guarded, cons(
        [
          al_at(b, 0n),
          effRet,
          (al_eq(effRet, sym("int")) ? xanStAssumeRange(se, al_at(b, 0n), xanFxMin(), xanFxMax()) : se)
        ],
        acc
      )));
    } else {
      return xanVcGuardRetBrs(tail(brs), retK, guarded, cons(b, acc));
    }
  }
}

/**
 * Verify call argument count and kind compatibility against a function or constructor signature; the callee's
 * or constructor's runtime guard re-validates an unvalidated (utd) argument's top-level shape.
 */
function xanVcCheckArgKinds(aks, pkinds, fnNm) {
  if (((aks === null) && (pkinds === null))) {
    return cons(true, null);
  } else if (((aks === null) || (pkinds === null))) {
    return xanErrCat("Arity mismatch in call to ", String(fnNm));
  } else if ((!(al_truthy(xanKindGuardCompatP(head(aks), head(pkinds), true))))) {
    return cons(
      null,
      ("Type mismatch in call to " + String(fnNm) + ": expected " + String(head(pkinds)) + ", got " + String(head(aks)))
    );
  } else {
    return xanVcCheckArgKinds(tail(aks), tail(pkinds), fnNm);
  }
}

/**
 * Constant vector literals #(...) / (__xa_vec_lit ...) have kind 'vec and exact length n.
 * Elements can be heterogeneous quoted datums, so do NOT assert element types.
 */
function xanVcEvalVecLit(st, n) {
  const ar = xanStAllocFresh(st, [sym("var"), "__vec_lit", sym("vec")]);
  const vid = head(ar);
  const lr = xanStVlen(tail(ar), vid);
  const s2 = xanStAddEqInt(tail(lr), xanLinAdd(xanLinVar(head(lr)), xanLinConst((0n - n))));
  return cons(true, [[vid, sym("vec"), s2]]);
}

/** Evaluate one quoted datum inside a vector literal against an expected tuple slot kind. */
function xanVcEvalVecLitDatum(el, ek, st) {
  if (numberp(el)) {
    const cr = xanStIntConst(st, el);
    const id = head(cr);
    const s1 = tail(cr);
    if ((!(al_truthy(xanKindCompatP(sym("int"), ek))))) {
      return cons(null, ("Tuple literal element type mismatch: expected " + String(ek) + ", got int"));
    } else {
      return xanLetOk((s2(
        (
          (al_eq(ek, sym("int")) || al_truthy(xanKindOptOrUnionHasIntP(ek)))
            ? xanVcProveRange(s1, id, xanFxMin(), xanFxMax(), "tuple literal i64 element fix61")
            : cons(true, s1)
        )
      ))(), cons(true, cons(id, s2)));
    }
  } else if (stringp(el)) {
    if ((!(al_truthy(xanKindCompatP(sym("str"), ek))))) {
      return cons(null, ("Tuple literal element type mismatch: expected " + String(ek) + ", got str"));
    } else {
      const ar = xanStLit(st, el, sym("str"));
      const lr = xanStVlen(tail(ar), head(ar));
      const s2 = xanStAddEqInt(tail(lr), xanLinAdd(xanLinVar(head(lr)), xanLinConst((0n - al_len(el)))));
      return cons(true, cons(head(ar), s2));
    }
  } else if (al_eq(el, true)) {
    if ((!(al_truthy(xanKindCompatP(sym("bool"), ek))))) {
      return cons(null, ("Tuple literal element type mismatch: expected " + String(ek) + ", got bool"));
    } else {
      return cons(true, cons(xanStTrueId(), st));
    }
  } else if ((el === null)) {
    if (al_truthy(xanListKindP(ek))) {
      const ar = xanStLit(st, null, ek);
      const lr = xanStVlen(tail(ar), head(ar));
      const s2 = xanStAddEqInt(tail(lr), xanLinVar(head(lr)));
      return cons(true, cons(head(ar), s2));
    } else if (al_truthy(xanOptKindP(ek))) {
      const ar = xanStLit(st, null, ek);
      return cons(true, cons(head(ar), tail(ar)));
    } else if (al_eq(ek, sym("bool"))) {
      return cons(true, cons(xanStFalseId(), st));
    } else {
      return cons(null, ("Tuple literal element type mismatch: expected " + String(ek) + ", got nil"));
    }
  } else if (symbolp(el)) {
    if ((!(al_truthy(xanKindCompatP(sym("sym"), ek))))) {
      return cons(null, ("Tuple literal element type mismatch: expected " + String(ek) + ", got sym"));
    } else {
      const ar = xanStLit(st, el, sym("sym"));
      return cons(true, cons(head(ar), tail(ar)));
    }
  } else if (vecp(el)) {
    return xanLetOk((brs(xanVcEvalVecLitTyped(st, xanVecToList(el), ek)))(), (() => {
      const b = head(brs);
      if ((!(al_truthy(xanKindCompatP(al_at(b, 1n), ek))))) {
        return cons(
          null,
          ("Tuple literal nested vector mismatch: expected " + String(ek) + ", got " + String(al_at(b, 1n)))
        );
      } else {
        return cons(true, cons(al_at(b, 0n), al_at(b, 2n)));
      }
    })());
  } else {
    return cons(null, "Unsupported datum in tuple vector literal");
  }
}

/** Check all quoted elements of a vector literal against expected tuple element kinds. */
function xanVcEvalTupleLitElems(els, eks, st, acc) {
  if (((els === null) && (eks === null))) {
    return cons(true, cons(reverse(acc), st));
  } else if (((els === null) || (eks === null))) {
    return cons(null, "Tuple literal arity mismatch");
  } else {
    return xanLetOk((r(xanVcEvalVecLitDatum(head(els), head(eks), st)))(), xanVcEvalTupleLitElems(tail(els), tail(eks), tail(r), cons(head(r), acc)));
  }
}

/** Evaluate a vector literal against an optional expected tuple kind, verifying arity and per-slot types. */
function xanVcEvalVecLitTyped(st, els, expK) {
  const tupK = (al_truthy(xanTupleKindP(expK)) ? expK : ((al_truthy(xanOptKindP(expK)) && al_truthy(xanTupleKindP(tail(expK)))) ? tail(expK) : null));
  if ((tupK === null)) {
    return xanVcEvalVecLit(st, xanProperListLen(els));
  } else {
    const eks = tail(tupK);
    const m = xanProperListLen(eks);
    const n = xanProperListLen(els);
    if ((!(n === m))) {
      return cons(null, ("Tuple literal arity mismatch: expected " + String(m) + ", got " + String(n)));
    } else {
      return xanLetOk((er(xanVcEvalTupleLitElems(els, eks, st, null)))(), (() => {
        const ids = head(er);
        const s1 = tail(er);
        const ar = xanStApp(s1, "tuple", sym("tuple"), ids, tupK);
        const tid = head(ar);
        const s2 = xanStAssumeTupleLen(tail(ar), tid, tupK);
        return cons(true, [[tid, tupK, s2]]);
      })());
    }
  }
}

/** Verify every element kind in a (vec ...) construction fits an expected homogeneous element kind and fix61 bounds. */
function xanVcCheckVecHomogElems(aids, aks, ek, st) {
  if ((aids === null)) {
    return cons(true, st);
  } else {
    const aid = head(aids);
    const ak = head(aks);
    if ((!(al_truthy(xanKindGuardCompatP(ak, ek, true))))) {
      return cons(null, ("vec element type mismatch: expected " + String(ek) + ", got " + String(ak)));
    } else {
      return xanLetOk((s1(
        (
          (al_eq(ak, sym("int")) && (al_eq(ek, sym("int")) || al_truthy(xanKindOptOrUnionHasIntP(ek))))
            ? xanVcProveRange(st, aid, xanFxMin(), xanFxMax(), "vec i64 element fix61")
            : cons(true, st)
        )
      ))(), xanVcCheckVecHomogElems(tail(aids), tail(aks), ek, s1));
    }
  }
}

/** Check whether any kind in a list is unvalidated (utd) or invalid for an inferred tuple slot. */
function xanVcInferTupleKinds(aks, hasUtd, acc) {
  if ((aks === null)) {
    return cons(true, cons(reverse(acc), hasUtd));
  } else {
    const ak = head(aks);
    if ((al_truthy(xanKindHasAnyP(ak)) || al_truthy(xanValuesKindP(ak)))) {
      return cons(null, "vec element has unmodeled/multi-value kind");
    } else {
      return xanVcInferTupleKinds(tail(aks), (al_truthy(hasUtd) ? hasUtd : xanUtdP(ak)), cons(xanStripUtd(ak), acc));
    }
  }
}

/** Prove fix61 bounds on every validated int slot of a constructed tuple. */
function xanVcProveTupleSlotRanges(aids, aks, eks, st) {
  if ((aids === null)) {
    return cons(true, st);
  } else {
    const aid = head(aids);
    const ak = head(aks);
    const ek = head(eks);
    return xanLetOk((s1(
      (
        (al_eq(ak, sym("int")) && (al_eq(ek, sym("int")) || al_truthy(xanKindOptOrUnionHasIntP(ek))))
          ? xanVcProveRange(st, aid, xanFxMin(), xanFxMax(), "tuple i64 element fix61")
          : cons(true, st)
      )
    ))(), xanVcProveTupleSlotRanges(tail(aids), tail(aks), tail(eks), s1));
  }
}

/** Return true if any semantic kind in a list is unvalidated (utd). */
function xanAnyUtdP(ks) {
  if ((ks === null)) {
    return null;
  } else if (al_truthy(xanUtdP(head(ks)))) {
    return true;
  } else {
    return xanAnyUtdP(tail(ks));
  }
}

/** Build symbolic tuple or vector terms across all branches of a (vec e1 ... eN) call. */
function xanVcEvalVecCtorBrs(brs, mode, targetK, acc) {
  if ((brs === null)) {
    return cons(true, reverse(acc));
  } else {
    const b = head(brs);
    const aids = al_at(b, 0n);
    const aks = al_at(b, 1n);
    const st = al_at(b, 2n);
    const n = xanProperListLen(aids);
    if (al_eq(mode, sym("tuple"))) {
      const eks = tail(targetK);
      return xanLetOk((_tc(xanVcCheckArgKinds(aks, eks, sym("tuple"))))(s1(xanVcProveTupleSlotRanges(aids, aks, eks, st))), (() => {
        const ar = xanStApp(s1, "tuple", sym("tuple"), aids, targetK);
        const tid = head(ar);
        const s2 = xanStAssumeTupleLen(tail(ar), tid, targetK);
        const rk = (al_truthy(xanAnyUtdP(aks)) ? xanUtdKind(targetK) : targetK);
        return xanVcEvalVecCtorBrs(tail(brs), mode, targetK, cons([tid, rk, s2], acc));
      })());
    } else if (al_eq(mode, sym("pvec-typed"))) {
      const ek = tail(targetK);
      return xanLetOk((s1(xanVcCheckVecHomogElems(aids, aks, ek, st)))(), (() => {
        const ar = xanStApp(s1, "vec", sym("vec"), aids, targetK);
        const vid = head(ar);
        const lr = xanStVlen(tail(ar), vid);
        const s2 = xanStAddEqInt(tail(lr), xanLinAdd(xanLinVar(head(lr)), xanLinConst((0n - n))));
        return xanVcEvalVecCtorBrs(tail(brs), mode, targetK, cons([vid, targetK, s2], acc));
      })());
    } else if (al_eq(mode, sym("raw-vec"))) {
      const ar = xanStAllocFresh(st, [sym("var"), "__vec", sym("vec")]);
      const vid = head(ar);
      const lr = xanStVlen(tail(ar), vid);
      const s2 = xanStAddEqInt(tail(lr), xanLinAdd(xanLinVar(head(lr)), xanLinConst((0n - n))));
      return xanVcEvalVecCtorBrs(tail(brs), mode, targetK, cons([vid, sym("vec"), s2], acc));
    } else {
      return xanLetOk((ir(xanVcInferTupleKinds(aks, null, null)))(), (() => {
        const eks = head(ir);
        const hasUtd = tail(ir);
        const tupK = cons(sym("tuple"), eks);
        return xanLetOk((s1(xanVcProveTupleSlotRanges(aids, aks, eks, st)))(), (() => {
          const ar = xanStApp(s1, "tuple", sym("tuple"), aids, tupK);
          const tid = head(ar);
          const s2 = xanStAssumeTupleLen(tail(ar), tid, tupK);
          const rk = (al_truthy(hasUtd) ? xanUtdKind(tupK) : tupK);
          return xanVcEvalVecCtorBrs(tail(brs), mode, targetK, cons([tid, rk, s2], acc));
        })());
      })());
    }
  }
}

/** Symbolically evaluate (vec e1 ... eN), validating tuple arity/slots when expected or inferring a tuple/vec kind. */
function xanVcEvalVecCtor(args, env, st, genv, expK) {
  const alen = xanProperListLen(args);
  const innerEk = (al_truthy(xanOptKindP(expK)) ? tail(expK) : expK);
  if (al_truthy(xanTupleKindP(innerEk))) {
    const m = xanProperListLen(tail(innerEk));
    if ((!(alen === m))) {
      return cons(null, ("Tuple arity mismatch: expected " + String(m) + " elements, got " + String(alen)));
    } else {
      return xanLetOk((ar(xanVcEvalArgsTyped(args, tail(innerEk), env, st, genv)))(), xanVcEvalVecCtorBrs(ar, sym("tuple"), innerEk, null));
    }
  } else if ((pairp(innerEk) && al_eq(head(innerEk), sym("vec")))) {
    return xanLetOk((ar(xanVcEvalArgsTyped(args, xanRepeatKind(alen, tail(innerEk), null), env, st, genv)))(), xanVcEvalVecCtorBrs(ar, sym("pvec-typed"), innerEk, null));
  } else if ((al_eq(innerEk, sym("vec")) || (alen === 0n))) {
    return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcEvalVecCtorBrs(ar, sym("raw-vec"), sym("vec"), null));
  } else {
    return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcEvalVecCtorBrs(ar, sym("infer"), null, null));
  }
}

/** Peel any synthetic narrowing wrapper (opt-unwrap / union-narrow) to obtain the underlying symbolic root term ID. */
function xanVcNarrowRootVid(vid, terms) {
  if ((!terms.has(vid))) {
    return vid;
  } else {
    const d = terms.get(vid);
    if ((al_eq(al_at(d, 0n), sym("app")) &&
      (al_eq(al_at(d, 1n), sym("opt-unwrap")) ||
        (pairp(al_at(d, 1n)) && al_eq(head(al_at(d, 1n)), sym("union-narrow")))) &&
      pairp(al_at(d, 2n)))) {
      return head(al_at(d, 2n));
    } else {
      return vid;
    }
  }
}

/** Narrow a union or nullable (? T) variable binding under predicate op with branch polarity across (env . state) pairs. */
function xanVcNarrowVarPredInEsts(sym_2, op, polarity, ests, acc) {
  if ((ests === null)) {
    return reverse(acc);
  } else {
    const es = head(ests);
    const env1 = head(es);
    const st1 = tail(es);
    if ((!env1.has(sym_2))) {
      return xanVcNarrowVarPredInEsts(sym_2, op, polarity, tail(ests), cons(es, acc));
    } else {
      const bk = env1.get(sym_2);
      const vid = head(bk);
      const k = tail(bk);
      const wasUtd = xanUtdP(k);
      const baseK = xanStripUtd(k);
      if ((!(al_truthy(xanOptKindP(baseK)) || al_truthy(xanUnionKindP(baseK))))) {
        return xanVcNarrowVarPredInEsts(sym_2, op, polarity, tail(ests), cons(es, acc));
      } else {
        const newK = xanNarrowKindByPred(op, polarity, baseK);
        if (((newK === null) || al_equal(newK, baseK))) {
          return xanVcNarrowVarPredInEsts(sym_2, op, polarity, tail(ests), cons(es, acc));
        } else {
          const effUtd = (al_truthy(wasUtd) ? wasUtd : xanBoolOrOptBoolP(newK));
          const nk = (al_truthy(effUtd) ? xanUtdKind(newK) : newK);
          const rootVid = xanVcNarrowRootVid(vid, al_at(st1, 1n));
          const uidPair = (
            al_eq(newK, sym("null"))
              ? cons(vid, st1)
              : xanStApp(st1, ("union-narrow:" + String(newK)), cons(sym("union-narrow"), newK), [rootVid], newK)
          );
          const uid = head(uidPair);
          const s2 = tail(uidPair);
          const s3 = (((!al_truthy(effUtd)) && al_eq(newK, sym("int"))) ? xanStAssumeRange(s2, uid, xanFxMin(), xanFxMax()) : (((!al_truthy(effUtd)) && al_truthy(xanTupleKindP(newK))) ? xanStAssumeTupleLen(s2, uid, newK) : (((!al_truthy(effUtd)) &&
            al_truthy(xanListKindP(newK)) &&
            ((al_eq(op, sym("pairp")) && al_truthy(polarity)) ||
              (al_eq(op, sym("null")) && (!al_truthy(polarity))))) ? (() => {
            const lr = xanStVlen(s2, uid);
            return xanStAddLe(tail(lr), xanLinAdd(xanLinVarC(head(lr), -1n), xanLinConst(1n)));
          })() : (((!al_truthy(effUtd)) &&
            al_truthy(xanListKindP(newK)) &&
            al_eq(op, sym("null")) &&
            al_truthy(polarity)) ? (() => {
            const lr = xanStVlen(s2, uid);
            return xanStAddEqInt(tail(lr), xanLinVar(head(lr)));
          })() : s2))));
          return xanVcNarrowVarPredInEsts(sym_2, op, polarity, tail(ests), cons(cons(mapPut(env1, sym_2, cons(uid, nk)), s3), acc));
        }
      }
    }
  }
}

/** Fold flow-sensitive narrowing over conjuncts of (and c1 c2 ...). */
function xanVcNarrowNonnullAnd(cs, ests) {
  if ((cs === null)) {
    return ests;
  } else {
    return xanVcNarrowNonnullAnd(tail(cs), xanVcNarrowNonnullEsts(head(cs), true, ests));
  }
}

/** Fold flow-sensitive narrowing over falsy disjuncts of (or c1 c2 ...). */
function xanVcNarrowNonnullOrFalse(cs, ests) {
  if ((cs === null)) {
    return ests;
  } else {
    return xanVcNarrowNonnullOrFalse(tail(cs), xanVcNarrowNonnullEsts(head(cs), null, ests));
  }
}

/** Narrow union (or ...) and nullable (? T) variables in (env . state) pairs under discriminating predicates and boolean connectives. */
function xanVcNarrowNonnullEsts(condE, polarity, ests) {
  if (((ests === null) ||
    (!pairp(condE)) ||
    (!al_truthy(xanProperListP(condE))) ||
    (!symbolp(head(condE))))) {
    return ests;
  } else {
    const hd = head(condE);
    const args = tail(condE);
    const n = xanProperListLen(args);
    const env0 = head(head(ests));
    if ((al_eq(hd, sym("not")) && (n === 1n) && (!env0.has(sym("not"))))) {
      return xanVcNarrowNonnullEsts(head(args), al_bool((!al_truthy(polarity))), ests);
    } else if ((al_eq(hd, sym("and")) && al_truthy(polarity) && (!env0.has(sym("and"))))) {
      return xanVcNarrowNonnullAnd(args, ests);
    } else if ((al_eq(hd, sym("or")) && (!al_truthy(polarity)) && (!env0.has(sym("or"))))) {
      return xanVcNarrowNonnullOrFalse(args, ests);
    } else if ((al_truthy(xanNarrowPredOpP(hd)) && (n === 1n) && symbolp(head(args)) && (!env0.has(hd)))) {
      return xanVcNarrowVarPredInEsts(head(args), hd, polarity, ests, null);
    } else {
      return ests;
    }
  }
}

/** Return true if any kind in a list is a multi-value (values ...) kind (nested values are forbidden). */
function xanVcHasValuesKindP(ks) {
  if ((ks === null)) {
    return null;
  } else if (al_truthy(xanValuesKindP(head(ks)))) {
    return true;
  } else {
    return xanVcHasValuesKindP(tail(ks));
  }
}

/** Ensure every branch produced by a 1-arg (values e) wrapper is a single value (never forwarding multi-value (values ...)). */
function xanVcCheckSingleValueBrs(brs) {
  if ((brs === null)) {
    return cons(true, null);
  } else if (al_truthy(xanValuesKindP(al_at(head(brs), 1n)))) {
    return cons(null, "Nested multi-value (values ...) cannot be wrapped inside 1-arg (values ...)");
  } else {
    return xanVcCheckSingleValueBrs(tail(brs));
  }
}

/** Pack evaluated multi-arg (values e1 ... eN) branches into symbolic (app 'values aids (values k1 ... kN)) terms. */
function xanVcEvalValuesBrs(brs, acc) {
  if ((brs === null)) {
    return cons(true, reverse(acc));
  } else {
    const b = head(brs);
    const aids = al_at(b, 0n);
    const aks = al_at(b, 1n);
    const st = al_at(b, 2n);
    if (al_truthy(xanVcHasValuesKindP(aks))) {
      return cons(null, "Nested (values ...) is not allowed inside (values ...)");
    } else {
      const vk = cons(sym("values"), aks);
      const ar = xanStApp(st, "values", sym("values"), aids, vk);
      return xanVcEvalValuesBrs(tail(brs), cons([head(ar), vk, tail(ar)], acc));
    }
  }
}

/** Resolve typed bind/mv-let binder specs into expected kinds (nil for bare binders), rejecting unique '!' and future. */
function xanVcResolveBindSpecs(pspecs, genv, ctx, acc) {
  if ((pspecs === null)) {
    return cons(true, reverse(acc));
  } else {
    const sp = head(pspecs);
    if ((!(al_truthy(al_at(sp, 1n))))) {
      return xanVcResolveBindSpecs(tail(pspecs), genv, ctx, cons(null, acc));
    } else {
      return xanLetOk((rk(xanVcResolveLocalKind(al_at(sp, 2n), genv, null, (ctx + " binder '" + String(al_at(sp, 0n)) + "'"))))(), (
        al_truthy(xanTypeIsUniqueP(head(rk)))
          ? cons(null, ("Unique '!' type is forbidden in " + ctx + " binder '" + String(al_at(sp, 0n)) + "'"))
          : xanVcResolveBindSpecs(tail(pspecs), genv, ctx, cons(tail(rk), acc))
      ));
    }
  }
}

/** Return true if every entry in a binder-kind list carries an explicit resolved kind. */
function xanVcAllNonnullP(xs) {
  if ((xs === null)) {
    return true;
  } else if ((head(xs) === null)) {
    return null;
  } else {
    return xanVcAllNonnullP(tail(xs));
  }
}

/**
 * Project opaque multi-value return slots into deterministic (val-slot i) symbolic terms, preserving utd/bool/opt-bool.
 * Inside a contract (mode 'off) the producing call never runs, so no slot inherits the callee's verified fix61/tuple
 * facts: each slot is an unvalidated term (an actual bind of the same call in a body hash-conses to that term and adds
 * its facts there).
 */
function xanVcProjectValSlots(vid, slotKs, idx, st, idsAcc, ksAcc) {
  if ((slotKs === null)) {
    return [reverse(idsAcc), reverse(ksAcc), st];
  } else {
    const sk = head(slotKs);
    const baseSk = xanStripUtd(sk);
    const inContract = al_eq(xanStMode(st), sym("off"));
    const bk = (al_truthy(xanUtdP(sk)) ? sk : (al_truthy(inContract) ? xanUtdKind(baseSk) : (al_truthy(xanBoolOrOptBoolP(sk)) ? xanUtdKind(sk) : sk)));
    const ar = xanStApp(st, ("val-slot:" + String(idx)), cons(sym("val-slot"), idx), [vid], baseSk);
    const sid = head(ar);
    const s1 = tail(ar);
    const s2 = (al_truthy(inContract) ? s1 : (al_eq(bk, sym("int")) ? xanStAssumeRange(s1, sid, xanFxMin(), xanFxMax()) : (al_truthy(xanTupleKindP(bk)) ? xanStAssumeTupleLen(s1, sid, bk) : s1)));
    return xanVcProjectValSlots(vid, tail(slotKs), al_wrap((idx + 1n)), s2, cons(sid, idsAcc), cons(bk, ksAcc));
  }
}

/** Bind extracted multi-value slot terms into env while checking explicit binder type annotations and fix61 bounds. */
function xanVcBindOneSlotList(names, bks, slotIds, slotKs, env, st, ctx) {
  if (((names === null) && (slotIds === null))) {
    return cons(true, cons(env, st));
  } else if (((names === null) || (slotIds === null))) {
    return cons(null, ("Arity mismatch in " + ctx));
  } else {
    const nm = head(names);
    const bk = head(bks);
    const sid = head(slotIds);
    const sk = head(slotKs);
    if ((bk === null)) {
      return xanVcBindOneSlotList(tail(names), tail(bks), tail(slotIds), tail(slotKs), mapPut(env, nm, cons(sid, sk)), st, ctx);
    } else if ((!(al_truthy(xanKindGuardCompatP(sk, bk, true))))) {
      return cons(
        null,
        ("Type mismatch in " + ctx + " for binder '" + String(nm) + "': expected " + String(bk) + ", got " + String(sk))
      );
    } else {
      return xanLetOk((s1(
        (
          (al_eq(sk, sym("int")) && (al_eq(bk, sym("int")) || al_truthy(xanKindOptOrUnionHasIntP(bk))))
            ? xanVcProveRange(st, sid, xanFxMin(), xanFxMax(), (ctx + " i64 binder fix61"))
            : cons(true, st)
        )
      ))(), (() => {
        const boundK = (al_truthy(xanUtdP(sk)) ? sk : ((al_truthy(xanOptKindP(bk)) || al_truthy(xanUnionKindP(bk))) ? bk : (al_eq(bk, sym("bool")) ? (al_eq(sk, sym("null")) ? sym("bool") : sk) : sk)));
        return xanVcBindOneSlotList(tail(names), tail(bks), tail(slotIds), tail(slotKs), mapPut(env, nm, cons(sid, boundK)), s1, ctx);
      })());
    }
  }
}

/** Convert direct (values ...) producer arg branches into bound (env . state) pairs for bind/mv-let. */
function xanVcBindFromArgBrs(names, bks, abrs, env, ctx, acc) {
  if ((abrs === null)) {
    return cons(true, reverse(acc));
  } else {
    const b = head(abrs);
    return xanLetOk((es(xanVcBindOneSlotList(names, bks, al_at(b, 0n), al_at(b, 1n), env, al_at(b, 2n), ctx)))(), xanVcBindFromArgBrs(names, bks, tail(abrs), env, ctx, cons(es, acc)));
  }
}

/** Convert general producer evaluation branches into bound (env . state) pairs for bind/mv-let. */
function xanVcBindFromProdBrs(names, bks, pbrs, env, ctx, acc) {
  if ((pbrs === null)) {
    return cons(true, reverse(acc));
  } else {
    const b = head(pbrs);
    const pid = al_at(b, 0n);
    const pk = al_at(b, 1n);
    const st = al_at(b, 2n);
    const pd = (al_at(st, 1n)).get(pid);
    const pv = ((al_eq(al_at(pd, 0n), sym("app")) &&
      al_eq(al_at(pd, 1n), sym("values")) &&
      al_truthy(xanValuesKindP(pk))) ? [al_at(pd, 2n), tail(pk), st] : (al_truthy(xanValuesKindP(pk)) ? xanVcProjectValSlots(pid, tail(pk), 0n, st, null, null) : [[pid], [pk], st]));
    return xanLetOk((es(xanVcBindOneSlotList(names, bks, al_at(pv, 0n), al_at(pv, 1n), env, al_at(pv, 2n), ctx)))(), xanVcBindFromProdBrs(names, bks, tail(pbrs), env, ctx, cons(es, acc)));
  }
}

/** Symbolically evaluate (bind specs prod body...) and (mv-let specs prod body...) with full (values ...) propagation. */
function xanVcEvalBind(hd, args, env, st, genv, expK) {
  if ((xanProperListLen(args) < 3n)) {
    return xanErrCat("Malformed ", String(hd));
  } else {
    const ctx = String(hd);
    const rawSpecs = nth(0n, args);
    const prod = nth(1n, args);
    const body = tail(tail(args));
    return xanLetOk((bv(xanParseBindSpecs(rawSpecs, ctx)))(bks(xanVcResolveBindSpecs(al_at(bv, 1n), genv, ctx, null))), (() => {
      const names = al_at(bv, 0n);
      const nb = xanProperListLen(names);
      if ((pairp(prod) && al_truthy(xanProperListP(prod)) && al_eq(head(prod), sym("values")))) {
        if ((!(xanProperListLen(tail(prod)) === nb))) {
          return cons(
            null,
            ("Arity mismatch in " + ctx + ": expected " + String(nb) + " value(s), got " + String(xanProperListLen(tail(prod))))
          );
        } else {
          return xanLetOk((abrs(xanVcEvalArgsTyped(tail(prod), bks, env, st, genv)))(ests(xanVcBindFromArgBrs(names, bks, abrs, env, ctx, null))), xanVcEvalOverEsts(body, ests, genv, expK, null));
        }
      } else {
        const prodEk = (al_truthy(xanVcAllNonnullP(bks)) ? ((nb === 1n) ? head(bks) : cons(sym("values"), bks)) : null);
        return xanLetOk((pbrs(xanVcEval(prod, env, st, genv, prodEk)))(ests(xanVcBindFromProdBrs(names, bks, pbrs, env, ctx, null))), xanVcEvalOverEsts(body, ests, genv, expK, null));
      }
    })());
  }
}

/**
 * Resolve mixed bare/typed lambda parameter specs against optional expected fn parameter kinds, rejecting unique '!'.
 * Returns `(cons t (cons fn-pkinds env-pkinds))`: unannotated params emit zero AOT entry guard, so `env-pkinds` binds them as unvalidated (`utd`).
 */
function xanVcResolveLambdaParams(pspecs, expPks, genv, fnAcc, envAcc) {
  if ((pspecs === null)) {
    return cons(true, cons(reverse(fnAcc), reverse(envAcc)));
  } else {
    const sp = head(pspecs);
    const epk = (pairp(expPks) ? head(expPks) : null);
    const nextEpks = (pairp(expPks) ? tail(expPks) : null);
    if (al_truthy(al_at(sp, 1n))) {
      return xanLetOk((rk(xanVcResolveLocalKind(al_at(sp, 2n), genv, null, ("lambda parameter '" + String(al_at(sp, 0n)) + "'"))))(), (
        al_truthy(xanTypeIsUniqueP(head(rk)))
          ? cons(null, ("Unique '!' type is forbidden in lambda parameter '" + String(al_at(sp, 0n)) + "'"))
          : xanVcResolveLambdaParams(tail(pspecs), nextEpks, genv, cons(tail(rk), fnAcc), cons(tail(rk), envAcc))
      ));
    } else {
      const fk = ((epk === null) ? sym("any") : epk);
      const ek = ((epk === null) ? sym("any") : xanUtdKind(epk));
      return xanVcResolveLambdaParams(tail(pspecs), nextEpks, genv, cons(fk, fnAcc), cons(ek, envAcc));
    }
  }
}

/** Return per-parameter runtime-guard booleans for lambda specs (t only for explicitly annotated ((x T)) params). */
function xanVcLambdaParamGuards(pspecs, acc) {
  if ((pspecs === null)) {
    return reverse(acc);
  } else {
    return xanVcLambdaParamGuards(tail(pspecs), cons(al_bool((!(al_at(head(pspecs), 1n) === null))), acc));
  }
}

/**
 * Validate one exit branch against an expected return kind (handling 1-arg/multi-arg values, (? i64), utd, and fix61).
 * `guarded-ret-p` is true only when AOT emits a runtime return guard (`def` non-`values` return or `lambda` with explicit
 * `-> RetType`); without it an unvalidated (utd) result is rejected instead of being promoted.
 */
function xanVcCheckRetValue(rid, rk, retK, guardedRetP, st, nm) {
  const effRet = xanUnwrapSingleVal(retK);
  const effRk = xanUnwrapSingleVal(rk);
  if (((guardedRetP === null) &&
    (al_truthy(xanUtdP(effRk)) ||
      (al_truthy(xanValuesKindP(effRk)) && al_truthy(xanAnyUtdP(tail(effRk))))))) {
    return cons(
      null,
      ("Unvalidated value cannot be returned across unguarded return in " + nm + ": " + String(rk))
    );
  } else if ((!(al_truthy(xanKindGuardCompatP(effRk, effRet, null))))) {
    return cons(null, ("Return type mismatch in " + nm + ": expected " + String(retK) + ", got " + String(rk)));
  } else if ((al_truthy(xanValuesKindP(effRet)) && al_truthy(xanValuesKindP(effRk)))) {
    const rd = (al_at(st, 1n)).get(rid);
    if ((al_eq(al_at(rd, 0n), sym("app")) && al_eq(al_at(rd, 1n), sym("values")))) {
      return xanVcCheckValuesRetRanges(al_at(rd, 2n), tail(effRk), tail(effRet), guardedRetP, st, nm);
    } else if (((guardedRetP === null) && al_truthy(xanAnyUtdP(tail(effRk))))) {
      return cons(null, ("Unvalidated value cannot be returned in unguarded (values ...) in " + nm));
    } else if (al_truthy(guardedRetP)) {
      const pv = xanVcProjectValSlots(rid, tail(effRk), 0n, st, null, null);
      return xanVcCheckValuesRetRanges(al_at(pv, 0n), al_at(pv, 1n), tail(effRet), guardedRetP, al_at(pv, 2n), nm);
    } else {
      return cons(true, st);
    }
  } else if (al_truthy(xanKindOptOrUnionHasIntP(effRet))) {
    if (al_eq(effRk, sym("int"))) {
      return xanVcProveRange(st, rid, xanFxMin(), xanFxMax(), ("return " + String(effRet) + " fix61 in " + nm));
    } else if (al_truthy(xanUtdP(effRk))) {
      return cons(null, ("Unvalidated value cannot be returned as " + String(effRet) + " in " + nm));
    } else {
      return cons(true, st);
    }
  } else if (((guardedRetP === null) && al_truthy(xanUtdP(effRk)) && (!al_truthy(xanBoolOrOptBoolP(effRet))))) {
    return cons(null, ("Unvalidated value cannot be returned without runtime return guard in " + nm));
  } else if ((!(al_eq(effRet, sym("int"))))) {
    if ((al_truthy(guardedRetP) && al_truthy(xanUtdP(effRk)) && (!al_truthy(xanBoolOrOptBoolP(effRet))))) {
      return xanStEvent(st, xanEvGuardKind(effRet), [rid]);
    } else {
      return cons(true, st);
    }
  } else if (al_truthy(xanUtdP(effRk))) {
    if (al_truthy(guardedRetP)) {
      return xanLetOk((se(xanStEvent(st, sym("fix"), [rid])))(), cons(true, xanStAssumeRange(se, rid, xanFxMin(), xanFxMax())));
    } else {
      return cons(null, ("Unvalidated value cannot be returned across unguarded i64 return in " + nm));
    }
  } else {
    return xanVcProveRange(st, rid, xanFxMin(), xanFxMax(), ("return i64 fix61 in " + nm));
  }
}

/** Verify all exit branches of a lambda body against an explicit or inferred return kind, utd soundness, and fix61 bounds. */
function xanVcCheckLambdaBrs(brs, retK, hasRet, infK, vcAcc, certAcc) {
  if ((brs === null)) {
    if ((infK === null)) {
      return cons(null, "Lambda body produced no reachable branches");
    } else {
      return cons(true, [infK, vcAcc, certAcc]);
    }
  } else {
    const b = head(brs);
    const rid = al_at(b, 0n);
    const rk = al_at(b, 1n);
    const st = al_at(b, 2n);
    if ((!(retK === null))) {
      return xanLetOk((stR(xanVcCheckRetValue(rid, rk, retK, hasRet, st, "lambda")))(), xanVcCheckLambdaBrs(tail(brs), retK, hasRet, retK, al_wrap((vcAcc + al_at(stR, 6n))), al_wrap((certAcc + al_at(stR, 7n)))));
    } else {
      const effRk = xanUnwrapSingleVal(rk);
      if ((al_truthy(xanUtdP(effRk)) ||
        (al_truthy(xanValuesKindP(effRk)) && al_truthy(xanAnyUtdP(tail(effRk)))))) {
        return cons(null, ("Unvalidated value cannot be returned from unannotated lambda: " + String(rk)));
      } else {
        const nextK = ((infK === null) ? effRk : (al_truthy(xanKindCompatP(effRk, infK)) ? infK : (al_truthy(xanKindCompatP(infK, effRk)) ? effRk : null)));
        if (((nextK === null) || al_truthy(xanKindHasAnyP(nextK)))) {
          return cons(
            null,
            ("Lambda branches have incompatible or unmodeled return types: " + String(infK) + " vs " + String(rk))
          );
        } else {
          return xanLetOk((stR(xanVcCheckRetValue(rid, effRk, nextK, null, st, "lambda")))(), xanVcCheckLambdaBrs(tail(brs), null, null, nextK, al_wrap((vcAcc + al_at(stR, 6n))), al_wrap((certAcc + al_at(stR, 7n)))));
        }
      }
    }
  }
}

/** Symbolically verify (lambda params [-> RetType] body...) and return a pure fn-typed term without leaking inner hyps. */
function xanVcEvalLambda(expr, env, st, genv, expK) {
  return xanLetOk((lv(xanSplitLambda(expr, "verified function")))(), (
    al_truthy(al_at(lv, 6n))
      ? cons(
        null,
        "Verification error: variadic &rest lambda is not modeled in verified pure code (fails closed)"
      )
      : (() => {
        const pnames = al_at(lv, 0n);
        const pspecs = al_at(lv, 1n);
        const hasRet = al_at(lv, 3n);
        const rawRet = al_at(lv, 4n);
        const body = al_at(lv, 5n);
        const np = xanProperListLen(pnames);
        const pguards = xanVcLambdaParamGuards(pspecs, null);
        const innerEk = (al_truthy(xanOptKindP(expK)) ? tail(expK) : expK);
        const ekBody = ((pairp(innerEk) && al_eq(head(innerEk), sym("fn"))) ? tail(innerEk) : ((pairp(innerEk) && al_eq(head(innerEk), sym("fn-eff"))) ? tail(tail(innerEk)) : null));
        const expPks = ((pairp(ekBody) && (xanProperListLen(head(ekBody)) === np)) ? head(ekBody) : null);
        const expRk = (pairp(ekBody) ? tail(ekBody) : null);
        return xanLetOk((pkPair(xanVcResolveLambdaParams(pspecs, expPks, genv, null, null)))(
          retK(
            (
              al_truthy(hasRet)
                ? xanLetOk((rk(xanVcResolveLocalKind(rawRet, genv, true, "lambda return type")))(), (
                  al_truthy(xanTypeIsUniqueP(head(rk)))
                    ? cons(null, ("Unique '!' type is forbidden in lambda return type: " + String(head(rk))))
                    : cons(true, tail(rk))
                ))
                : cons(true, expRk)
            )
          )
        ), (() => {
          const pkinds = head(pkPair);
          const envPkinds = tail(pkPair);
          const baseVc = al_at(st, 6n);
          const baseCert = al_at(st, 7n);
          const stIn = xanStWithEvs(xanStWithCounts(st, 0n, 0n), null, null);
          const pv = xanVcAllocParamsG(pnames, envPkinds, pguards, 0n, stIn, env, null, null, true);
          const st1 = al_at(pv, 0n);
          const lamEnv = al_at(pv, 1n);
          const gLam = xanGeForLambda(genv);
          return xanLetOk((brs(xanVcEvalProgn(body, lamEnv, st1, gLam, retK)))(chk(xanVcCheckLambdaBrs(brs, retK, hasRet, null, 0n, 0n))), (() => {
            const finalRk = al_at(chk, 0n);
            const fnK = cons(sym("fn"), cons(pkinds, finalRk));
            const stCnt = xanStWithCounts(st, al_wrap((baseVc + al_at(chk, 1n))), al_wrap((baseCert + al_at(chk, 2n))));
            const lamDesc = [pnames, pkinds, pguards, hasRet, finalRk, body, env];
            const ar = xanStAllocFresh(stCnt, [sym("var"), "__lambda", fnK, lamDesc]);
            return cons(true, [[head(ar), fnK, tail(ar)]]);
          })());
        })());
      })()
  ));
}

/** Partition symbolic `or` operand branches into truthy short-circuit results and falsy continuation states. */
function xanVcEvalOrSplitBrs(brs, tbrAcc, fstAcc) {
  if ((brs === null)) {
    return cons(true, cons(reverse(tbrAcc), reverse(fstAcc)));
  } else {
    const b = head(brs);
    const vid = al_at(b, 0n);
    const k = al_at(b, 1n);
    const s1 = al_at(b, 2n);
    if ((!al_truthy(xanBoolishKindP(k)))) {
      return xanErrCat("Expected bool operand in value-position 'or', got ", String(k));
    } else {
      return xanLetOk((tPr(xanVcPruneStates([xanStAddTne(s1, vid, xanStFalseId())], null)))(fPr(xanVcPruneStates([xanStAddTeq(s1, vid, xanStFalseId())], null))), (() => {
        const tbrs = xanVcStsToBrs(tPr, vid, k, null);
        return xanVcEvalOrSplitBrs(tail(brs), xanRevAppend(tbrs, tbrAcc), xanRevAppend(fPr, fstAcc));
      })());
    }
  }
}

/** Evaluate remaining value-position `or` operands across every narrowed falsy (env . state) pair. */
function xanVcEvalOrOnEsts(args, ests, genv, expK, acc) {
  if ((ests === null)) {
    return cons(true, reverse(acc));
  } else {
    const es = head(ests);
    return xanLetOk((r(xanVcEvalOr(args, head(es), tail(es), genv, expK)))(), xanVcEvalOrOnEsts(args, tail(ests), genv, expK, xanRevAppend(r, acc)));
  }
}

/** Symbolically evaluate short-circuiting value-position `(or ...)` without duplicating operand effects or capturing temps. */
function xanVcEvalOr(args, env, st, genv, expK) {
  if ((args === null)) {
    return cons(true, [[xanStFalseId(), sym("bool"), st]]);
  } else if ((tail(args) === null)) {
    return xanVcEval(head(args), env, st, genv, expK);
  } else {
    return xanLetOk((er(xanVcEval(head(args), env, st, genv, null)))(
      sp(xanVcEvalOrSplitBrs(er, null, null)),
      fbrs(xanVcEvalOrOnEsts(tail(args), xanVcNarrowNonnullEsts(head(args), null, xanVcTagEnv(env, tail(sp), null)), genv, expK, null))
    ), cons(true, xanAppendFast(head(sp), fbrs)));
  }
}

/** Evaluate remaining value-position `and` operands across every narrowed truthy (env . state) pair. */
function xanVcEvalAndOnEsts(args, ests, genv, expK, acc) {
  if ((ests === null)) {
    return cons(true, reverse(acc));
  } else {
    const es = head(ests);
    return xanLetOk((r(xanVcEvalAnd(args, head(es), tail(es), genv, expK)))(), xanVcEvalAndOnEsts(args, tail(ests), genv, expK, xanRevAppend(r, acc)));
  }
}

/** Symbolically evaluate short-circuiting value-position `(and ...)` returning the final operand or false on short-circuit. */
function xanVcEvalAnd(args, env, st, genv, expK) {
  if ((args === null)) {
    return cons(true, [[xanStTrueId(), sym("bool"), st]]);
  } else if ((tail(args) === null)) {
    return xanVcEval(head(args), env, st, genv, expK);
  } else {
    return xanLetOk((cr(xanVcEvalCond(head(args), env, st, genv)))(
      tbrs(xanVcEvalAndOnEsts(tail(args), xanVcNarrowNonnullEsts(head(args), true, xanVcTagEnv(env, head(cr), null)), genv, expK, null)),
      fbrs(xanVcEvalOnSts(null, env, tail(cr), genv, expK, null))
    ), cons(true, xanAppendFast(tbrs, fbrs)));
  }
}

/** Main Symbolic Expression Evaluator -> (cons t (list (vec val-id kind st))) | (cons nil err) */
function xanVcEval(expr, env, st, genv, expK) {
  if (numberp(expr)) {
    const cr = xanStIntConst(st, expr);
    return cons(true, [[head(cr), sym("int"), tail(cr)]]);
  } else if (al_eq(expr, true)) {
    return cons(true, [[xanStTrueId(), sym("bool"), st]]);
  } else if ((expr === null)) {
    if (((!(expK === null)) && al_truthy(xanListKindP(expK)))) {
      const ar = xanStLit(st, null, expK);
      const lr = xanStVlen(tail(ar), head(ar));
      const s2 = xanStAddEqInt(tail(lr), xanLinVar(head(lr)));
      return cons(true, [[head(ar), expK, s2]]);
    } else if (((!(expK === null)) && al_truthy(xanOptKindP(expK)))) {
      const ar = xanStLit(st, null, expK);
      return cons(true, [[head(ar), expK, tail(ar)]]);
    } else if (al_eq(expK, sym("bool"))) {
      return cons(true, [[xanStFalseId(), sym("bool"), st]]);
    } else {
      return cons(true, [[xanStFalseId(), sym("null"), st]]);
    }
  } else if (stringp(expr)) {
    const ar = xanStLit(st, expr, sym("str"));
    const lr = xanStVlen(tail(ar), head(ar));
    const s2 = xanStAddEqInt(tail(lr), xanLinAdd(xanLinVar(head(lr)), xanLinConst((0n - al_len(expr)))));
    return cons(true, [[head(ar), sym("str"), s2]]);
  } else if (vecp(expr)) {
    return xanVcEvalVecLitTyped(st, xanVecToList(expr), expK);
  } else if (symbolp(expr)) {
    if (env.has(expr)) {
      const bk = env.get(expr);
      return cons(true, [[head(bk), tail(bk), st]]);
    } else if ((xanGeVmap(genv).has(expr) && (al_at(xanGeVmap(genv).get(expr), 2n) === null))) {
      return cons(
        null,
        ("Nullary ADT constructor '" + String(expr) + "' must be called as (" + String(expr) + ") in expression position")
      );
    } else {
      return xanErrCat("Unbound variable in verified function: ", String(expr));
    }
  } else if ((pairp(expr) && al_truthy(xanProperListP(expr)) && symbolp(head(expr)))) {
    const hd = head(expr);
    const args = tail(expr);
    const alen = xanProperListLen(args);
    if (env.has(hd)) {
      return cons(null, ("Hygiene violation: cannot call local variable '" + String(hd) + "'"));
    } else if (al_eq(hd, sym("__xan_float"))) {
      return cons(null, "Unsupported float literal syntax in Alien");
    } else if ((al_eq(hd, sym("quote")) && (alen === 1n))) {
      const qv = head(args);
      if (symbolp(qv)) {
        const ar = xanStLit(st, qv, sym("sym"));
        return cons(true, [[head(ar), sym("sym"), tail(ar)]]);
      } else if ((qv === null)) {
        const lk = (((!(expK === null)) && al_truthy(xanListKindP(expK))) ? expK : sym("empty-list"));
        const ar = xanStLit(st, null, lk);
        const lr = xanStVlen(tail(ar), head(ar));
        const s2 = xanStAddEqInt(tail(lr), xanLinVar(head(lr)));
        return cons(true, [[head(ar), lk, s2]]);
      } else {
        return cons(null, "Unsupported quoted literal in verified contract");
      }
    } else if (al_eq(hd, sym("__xa_vec_lit"))) {
      return xanVcEvalVecLitTyped(st, args, expK);
    } else if (al_eq(hd, sym("and"))) {
      return xanVcEvalAnd(args, env, st, genv, expK);
    } else if (al_eq(hd, sym("or"))) {
      return xanVcEvalOr(args, env, st, genv, expK);
    } else if ((al_eq(hd, sym("<")) ||
      al_eq(hd, sym("<=")) ||
      al_eq(hd, sym(">")) ||
      al_eq(hd, sym(">=")) ||
      al_eq(hd, sym("=")) ||
      al_eq(hd, sym("fx<")) ||
      al_eq(hd, sym("fx<=")) ||
      al_eq(hd, sym("fx>")) ||
      al_eq(hd, sym("fx>=")) ||
      al_eq(hd, sym("fx=")) ||
      al_eq(hd, sym("equal")) ||
      al_eq(hd, sym("eq")) ||
      al_eq(hd, sym("not")) ||
      al_eq(hd, sym("null")) ||
      al_eq(hd, sym("pairp")) ||
      al_truthy(xanTypePredOpP(hd)))) {
      return xanLetOk((cr(xanVcEvalCond(expr, env, st, genv)))(), (() => {
        const tbrs = xanVcStsToBrs(head(cr), xanStTrueId(), sym("bool"), null);
        const fbrs = xanVcStsToBrs(tail(cr), xanStFalseId(), sym("bool"), null);
        return cons(true, xanAppendFast(tbrs, fbrs));
      })());
    } else if ((al_eq(hd, sym("+")) && (alen >= 2n))) {
      if ((alen === 2n)) {
        return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcEvalArithOp(sym("+"), null, ar, null));
      } else {
        return xanVcEval(cons(sym("+"), cons([sym("+"), nth(0n, args), nth(1n, args)], tail(tail(args)))), env, st, genv, expK);
      }
    } else if ((al_eq(hd, sym("*")) && (alen >= 2n))) {
      if ((alen === 2n)) {
        return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcEvalArithOp(sym("*"), null, ar, null));
      } else {
        return xanVcEval(cons(sym("*"), cons([sym("*"), nth(0n, args), nth(1n, args)], tail(tail(args)))), env, st, genv, expK);
      }
    } else if ((al_eq(hd, sym("-")) && (alen === 1n))) {
      return xanVcEval([sym("-"), 0n, head(args)], env, st, genv, expK);
    } else if ((al_eq(hd, sym("-")) && (alen >= 2n))) {
      if ((alen === 2n)) {
        return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcEvalArithOp(sym("-"), null, ar, null));
      } else {
        return xanVcEval(cons(sym("-"), cons([sym("-"), nth(0n, args), nth(1n, args)], tail(tail(args)))), env, st, genv, expK);
      }
    } else if (((al_eq(hd, sym("/")) || al_eq(hd, sym("mod"))) && (alen === 2n))) {
      return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcEvalArithOp(hd, null, ar, null));
    } else if (((al_eq(hd, sym("fx+")) ||
        al_eq(hd, sym("fx-")) ||
        al_eq(hd, sym("fx*")) ||
        al_eq(hd, sym("fx/")) ||
        al_eq(hd, sym("fxmod")) ||
        al_eq(hd, sym("fxshl"))) &&
      (alen === 2n))) {
      return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcEvalArithOp(hd, true, ar, null));
    } else if ((al_eq(hd, sym("if")) && ((alen === 2n) || (alen === 3n)))) {
      const condE = nth(0n, args);
      const tE = nth(1n, args);
      const eE = ((alen === 3n) ? nth(2n, args) : null);
      return xanLetOk((cr(xanVcEvalCond(condE, env, st, genv)))(), (() => {
        const tEsts = xanVcNarrowNonnullEsts(condE, true, xanVcTagEnv(env, head(cr), null));
        const fEsts = xanVcNarrowNonnullEsts(condE, null, xanVcTagEnv(env, tail(cr), null));
        const tr0 = xanVcEvalOverEsts([tE], tEsts, genv, expK, null);
        if (al_truthy(head(tr0))) {
          const tk = (
            ((expK === null) &&
              pairp(tail(tr0)) &&
              (!(al_eq(al_at(head(tail(tr0)), 1n), sym("empty-list")))))
              ? xanStripUtd(al_at(head(tail(tr0)), 1n))
              : expK
          );
          const er0 = xanVcEvalOverEsts([eE], fEsts, genv, tk, null);
          const er1 = (
            ((head(er0) === null) && (expK === null) && (!(tk === null)))
              ? xanVcEvalOverEsts([eE], fEsts, genv, null, null)
              : er0
          );
          if (al_truthy(head(er1))) {
            return cons(true, xanAppendFast(tail(tr0), tail(er1)));
          } else {
            return er1;
          }
        } else if ((!(expK === null))) {
          return tr0;
        } else {
          return xanLetOk((er0(xanVcEvalOverEsts([eE], fEsts, genv, null, null)))(), (() => {
            const ek = (
              (pairp(er0) && (!(al_eq(al_at(head(er0), 1n), sym("empty-list")))))
                ? xanStripUtd(al_at(head(er0), 1n))
                : null
            );
            if ((ek === null)) {
              return tr0;
            } else {
              return xanLetOk((tr1(xanVcEvalOverEsts([tE], tEsts, genv, ek, null)))(), cons(true, xanAppendFast(tr1, er0)));
            }
          })());
        }
      })());
    } else if (al_eq(hd, sym("cond"))) {
      return xanVcEvalCondClauses(args, [cons(env, st)], genv, expK, null);
    } else if ((al_eq(hd, sym("case")) && (alen >= 2n))) {
      return xanLetOk((ccr(xanCaseValidateClauses(tail(args), null, null)))(sr(xanVcEval(head(args), env, st, genv, null))), xanVcEvalCaseBrs(tail(args), sr, env, genv, expK, null));
    } else if ((al_eq(hd, sym("match")) && (alen >= 2n))) {
      return xanLetOk((sr(xanVcEval(head(args), env, st, genv, null)))(), xanVcEvalMatchBrs(tail(args), sr, env, genv, expK, null));
    } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*")))) {
      if ((alen < 2n)) {
        return xanErrCat("Malformed ", String(hd));
      } else {
        return xanLetOk((br(xanVcEvalLetBinds(head(args), env, [cons(env, st)], al_eq(hd, sym("let*")), genv)))(), xanVcEvalOverEsts(tail(args), br, genv, expK, null));
      }
    } else if ((al_eq(hd, sym("bind")) || al_eq(hd, sym("mv-let")))) {
      return xanVcEvalBind(hd, args, env, st, genv, expK);
    } else if (al_eq(hd, sym("values"))) {
      if ((alen === 0n)) {
        return cons(null, "Malformed (values): requires at least 1 argument");
      } else if ((alen === 1n)) {
        const ek1 = (
          (al_truthy(xanValuesKindP(expK)) && (xanProperListLen(tail(expK)) === 1n))
            ? head(tail(expK))
            : expK
        );
        return xanLetOk((er(xanVcEval(head(args), env, st, genv, ek1)))(_sv(xanVcCheckSingleValueBrs(er))), cons(true, er));
      } else {
        const slotEks = (
          (al_truthy(xanValuesKindP(expK)) && (xanProperListLen(tail(expK)) === alen))
            ? tail(expK)
            : null
        );
        return xanLetOk((ar(xanVcEvalArgsTyped(args, slotEks, env, st, genv)))(), xanVcEvalValuesBrs(ar, null));
      }
    } else if (al_eq(hd, sym("lambda"))) {
      return xanVcEvalLambda(expr, env, st, genv, expK);
    } else if ((al_eq(hd, sym("progn")) || al_eq(hd, sym("with-arena")))) {
      return xanVcEvalProgn(args, env, st, genv, expK);
    } else if ((al_eq(hd, sym("cons")) && (alen === 2n))) {
      const isPair = (pairp(expK) && al_eq(head(expK), sym("pair")));
      const headEk = (al_truthy(isPair) ? head(tail(expK)) : ((pairp(expK) && al_eq(head(expK), sym("list"))) ? tail(expK) : null));
      const tailEk = (al_truthy(isPair) ? tail(tail(expK)) : (((!(expK === null)) && al_truthy(xanListKindP(expK))) ? expK : sym("empty-list")));
      return xanLetOk((ar(xanVcEvalArgsTyped(args, [headEk, tailEk], env, st, genv)))(), xanVcEvalConsBrs(ar, expK, null));
    } else if (al_eq(hd, sym("list"))) {
      if ((args === null)) {
        return xanVcEval(null, env, st, genv, (((!(expK === null)) && al_truthy(xanListKindP(expK))) ? expK : sym("empty-list")));
      } else {
        return xanVcEval([sym("cons"), head(args), cons(sym("list"), tail(args))], env, st, genv, expK);
      }
    } else if (al_eq(hd, sym("vec"))) {
      return xanVcEvalVecCtor(args, env, st, genv, expK);
    } else if ((al_eq(hd, sym("i64-vec-len")) ||
      al_eq(hd, sym("i32-vec-len")) ||
      al_eq(hd, sym("u8-vec-len")) ||
      al_eq(hd, sym("f32-vec-len")) ||
      al_eq(hd, sym("i64-vec-make")) ||
      al_eq(hd, sym("i32-vec-make")) ||
      al_eq(hd, sym("u8-vec-make")) ||
      al_eq(hd, sym("f32-vec-make")) ||
      al_eq(hd, sym("i64-vec-ref")) ||
      al_eq(hd, sym("i32-vec-ref")) ||
      al_eq(hd, sym("u8-vec-ref")) ||
      al_eq(hd, sym("f32-vec-ref")) ||
      al_eq(hd, sym("i64-vec-set")) ||
      al_eq(hd, sym("i32-vec-set")) ||
      al_eq(hd, sym("u8-vec-set")) ||
      al_eq(hd, sym("f32-vec-set")) ||
      al_eq(hd, sym("i32-vec-add")) ||
      al_eq(hd, sym("f32-vec-add")) ||
      al_eq(hd, sym("i32-vec-dot")) ||
      al_eq(hd, sym("f32-vec-scale")) ||
      al_eq(hd, sym("u8-vec-find")) ||
      al_eq(hd, sym("i64-vec-sum")) ||
      al_eq(hd, sym("i32-vec-sum")) ||
      al_eq(hd, sym("u8-vec-sum")) ||
      al_eq(hd, sym("vec-len")) ||
      al_eq(hd, sym("vec-ref")) ||
      al_eq(hd, sym("len")) ||
      al_eq(hd, sym("length")))) {
      return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcEvalVecOp(hd, ar, null));
    } else if ((al_eq(hd, sym("map-get-or")) ||
      al_eq(hd, sym("get-or")) ||
      al_eq(hd, sym("vec-get-or")) ||
      al_eq(hd, sym("pvec-get-or")))) {
      return xanLetOk((ar(xanVcEvalArgsTyped(args, [null, null, expK], env, st, genv)))(), xanVcEvalSafeStdlib(hd, ar, null));
    } else if (al_eq(hd, sym("list-head-or"))) {
      return xanLetOk((ar(xanVcEvalArgsTyped(args, [sym("empty-list"), expK], env, st, genv)))(), xanVcEvalSafeStdlib(hd, ar, null));
    } else if (al_eq(hd, sym("try-parse-lisp"))) {
      return xanLetOk((ar(xanVcEvalArgs(args, env, st, genv)))(), xanVcEvalSafeStdlib(hd, ar, null));
    } else if (xanGeVmap(genv).has(hd)) {
      const eks = xanVcExpectedAdtArgKs(hd, genv, expK);
      return xanLetOk((ar(xanVcEvalArgsTyped(args, eks, env, st, genv)))(), xanVcEvalAdtCtor(hd, ar, genv, expK, null));
    } else if (xanGeSopmap(genv).has(hd)) {
      const sinfo = xanGeSopmap(genv).get(hd);
      const eks = xanVcExpectedStructArgKs(sinfo, genv, expK);
      return xanLetOk((ar(xanVcEvalArgsTyped(args, eks, env, st, genv)))(), xanVcEvalStructOp(sinfo, ar, genv, expK, null));
    } else if (xanGeTsigs(genv).has(hd)) {
      const sig = xanGeTsigs(genv).get(hd);
      const pkinds = ((al_at(sig, 8n) === null) ? al_at(sig, 1n) : null);
      return xanLetOk((ar(xanVcEvalArgsTyped(args, pkinds, env, st, genv)))(), xanVcEvalFnCall(hd, ar, genv, expK, null));
    } else {
      return cons(null, ("Unsupported or unmodeled op in verified contract/body: (" + String(hd) + " ...)"));
    }
  } else {
    return cons(null, "Unsupported expression in verified function");
  }
}

/** Wrap each path state in a list with a shared symbolic result term ID and kind. */
function xanVcStsToBrs(sts, vid, k, acc) {
  if ((sts === null)) {
    return reverse(acc);
  } else {
    return xanVcStsToBrs(tail(sts), vid, k, cons([vid, k, head(sts)], acc));
  }
}

/** Symbolically evaluate an expression on every state in a list while enforcing the 128-branch cap. */
function xanVcEvalOnSts(expr, env, sts, genv, expK, acc) {
  if ((sts === null)) {
    return cons(true, reverse(acc));
  } else {
    return xanLetOk((r(xanVcEval(expr, env, head(sts), genv, expK)))(), (() => {
      const nacc = xanRevAppend(r, acc);
      if ((xanProperListLen(nacc) > 128n)) {
        return cons(null, "Verification failed: branch limit (128) exceeded");
      } else {
        return xanVcEvalOnSts(expr, env, tail(sts), genv, expK, nacc);
      }
    })());
  }
}

/** Evaluate a cond test predicate across (env . state) pairs, returning narrowed true and false (env . state) lists. */
function xanVcCondMapEsts(pred, ests, genv, tacc, facc) {
  if ((ests === null)) {
    return cons(true, cons(reverse(tacc), reverse(facc)));
  } else {
    const es = head(ests);
    const env1 = head(es);
    const st1 = tail(es);
    return xanLetOk((r(xanVcEvalCond(pred, env1, st1, genv)))(), xanVcCondMapEsts(pred, tail(ests), genv, xanRevAppend(xanVcNarrowNonnullEsts(pred, true, xanVcTagEnv(env1, head(r), null)), tacc), xanRevAppend(xanVcNarrowNonnullEsts(pred, null, xanVcTagEnv(env1, tail(r), null)), facc)));
  }
}

/** Convert fallthrough (env . state) pairs of a cond expression into nil/false return branches. */
function xanVcEstsToFalseBrs(ests, acc) {
  if ((ests === null)) {
    return reverse(acc);
  } else {
    return xanVcEstsToFalseBrs(tail(ests), cons([xanStFalseId(), sym("bool"), tail(head(ests))], acc));
  }
}

/** Symbolically evaluate cond clauses sequentially with nullable narrowing, returning false/nil on fallthrough. */
function xanVcEvalCondClauses(cls, ests, genv, expK, acc) {
  if ((ests === null)) {
    return cons(true, reverse(acc));
  } else if ((cls === null)) {
    if (((!(expK === null)) && (al_truthy(xanListKindP(expK)) || al_truthy(xanOptKindP(expK))))) {
      return xanLetOk((fr(xanVcEvalOverEsts([null], ests, genv, expK, null)))(), cons(true, xanRevAppend(acc, fr)));
    } else {
      return cons(true, xanRevAppend(acc, xanVcEstsToFalseBrs(ests, null)));
    }
  } else {
    const cl = head(cls);
    const test = head(cl);
    const body = tail(cl);
    return xanLetOk((cr(xanVcCondMapEsts(test, ests, genv, null, null)))(), (() => {
      const tests = head(cr);
      const fests = tail(cr);
      return xanLetOk((tr(xanVcEvalOverEsts(body, tests, genv, expK, null)))(), xanVcEvalCondClauses(tail(cls), fests, genv, expK, xanRevAppend(tr, acc)));
    })());
  }
}

/** Validate case clause structure and reject duplicate default (t/else) branches or improper datum lists. */
function xanCaseValidateClauses(cls, seenDef, seenKeys) {
  if ((cls === null)) {
    return cons(true, null);
  } else {
    const cl = head(cls);
    if ((!(pairp(cl) && al_truthy(xanProperListP(cl)) && (xanProperListLen(cl) >= 2n)))) {
      return cons(null, "Malformed case clause");
    } else {
      const keys = head(cl);
      if ((al_eq(keys, sym("else")) || al_eq(keys, true))) {
        if (al_truthy(seenDef)) {
          return cons(null, "Duplicate else clause in case");
        } else {
          return xanCaseValidateClauses(tail(cls), true, seenKeys);
        }
      } else if ((pairp(keys) && (!al_truthy(xanProperListP(keys))))) {
        return cons(null, "Malformed case datum list");
      } else {
        return xanLetOk((sk2(xanCaseAddKeys((pairp(keys) ? keys : ((keys === null) ? null : [keys])), seenKeys)))(), xanCaseValidateClauses(tail(cls), seenDef, sk2));
      }
    }
  }
}

/** Type-prefixed tag of a case datum (compiler parity with xa-chk-case-key-tag: distinct types never collide). */
function xanCaseKeyTag(k) {
  if ((k === null)) {
    return "o:nil";
  } else if (symbolp(k)) {
    return ("y:" + stringDowncase(String(k)));
  } else if (numberp(k)) {
    return ("n:" + String(k));
  } else if (stringp(k)) {
    return ("s:" + k);
  } else {
    return ("o:" + formatSexp(k));
  }
}

/** Add a clause's datums to the seen tags, failing like the compiler on any key repeated across or within arms. */
function xanCaseAddKeys(ks, seen) {
  if ((!pairp(ks))) {
    return cons(true, seen);
  } else {
    const tag = xanCaseKeyTag(head(ks));
    if (al_truthy(member(tag, seen))) {
      return cons(null, ("Duplicate case key " + ((head(ks) === null) ? "nil" : String(head(ks)))));
    } else {
      return xanCaseAddKeys(tail(ks), cons(tag, seen));
    }
  }
}

/** Split a state across a case clause's default marker, single datum, or datum list. */
function xanVcCaseMatchKeys(keys, sv, sk, st) {
  if ((al_eq(keys, sym("else")) || al_eq(keys, true))) {
    return cons(true, cons([st], null));
  } else if ((keys === null)) {
    return cons(true, cons(null, [st]));
  } else if ((pairp(keys) && al_truthy(xanProperListP(keys)))) {
    return xanVcCaseMatchKeyList(keys, sv, sk, [st], null);
  } else {
    return xanVcCaseMatchKeyList([keys], sv, sk, [st], null);
  }
}

/** Match a case clause's list of literal datums sequentially, accumulating matched and unmatched states. */
function xanVcCaseMatchKeyList(ks, sv, sk, remSts, macc) {
  if (((ks === null) || (remSts === null))) {
    return cons(true, cons(reverse(macc), remSts));
  } else {
    const k = head(ks);
    return xanLetOk((r(xanVcCaseOneKey(k, sv, sk, remSts, null, null)))(), xanVcCaseMatchKeyList(tail(ks), sv, sk, tail(r), xanRevAppend(head(r), macc)));
  }
}

/** Split states on equality/disequality against one integer, symbol, or string case datum. */
function xanVcCaseOneKey(k, sv, sk, sts, macc, facc) {
  if ((sts === null)) {
    return xanLetOk((mp(xanVcPruneStates(reverse(macc), null)))(fp(xanVcPruneStates(reverse(facc), null))), cons(true, cons(mp, fp)));
  } else {
    const st = head(sts);
    if ((numberp(k) && al_eq(sk, sym("int")))) {
      return xanVcCaseOneKey(k, sv, sk, tail(sts), cons(xanStAddEqInt(st, xanLinAdd(xanLinVar(sv), xanLinConst((0n - k)))), macc), cons(
        xanStAddLe(st, xanLinAdd(xanLinVarC(sv, -1n), xanLinConst((k + 1n)))),
        cons(xanStAddLe(st, xanLinAdd(xanLinVar(sv), xanLinConst((1n + (0n - k))))), facc)
      ));
    } else if ((symbolp(k) && al_eq(sk, sym("sym")))) {
      const lr = xanStLit(st, k, sym("sym"));
      return xanVcCaseOneKey(k, sv, sk, tail(sts), cons(xanStAddTeq(tail(lr), sv, head(lr)), macc), cons(xanStAddTne(tail(lr), sv, head(lr)), facc));
    } else if ((stringp(k) && al_eq(sk, sym("str")))) {
      const lr = xanStLit(st, k, sym("str"));
      return xanVcCaseOneKey(k, sv, sk, tail(sts), cons(xanStAddTeq(tail(lr), sv, head(lr)), macc), cons(xanStAddTne(tail(lr), sv, head(lr)), facc));
    } else {
      return cons(null, "Unsupported case key type in verified function");
    }
  }
}

/** Symbolically evaluate case clauses across surviving scrutinee states, returning nil on fallthrough. */
function xanVcEvalCaseClauses(cls, sv, sk, env, sts, genv, expK, acc) {
  if ((sts === null)) {
    return cons(true, reverse(acc));
  } else if ((cls === null)) {
    if (((!(expK === null)) && al_truthy(xanListKindP(expK)))) {
      return xanLetOk((fr(xanVcEvalOnSts(null, env, sts, genv, expK, null)))(), cons(true, xanRevAppend(acc, fr)));
    } else {
      return cons(true, xanRevAppend(acc, xanVcStsToBrs(sts, xanStFalseId(), sym("bool"), null)));
    }
  } else {
    const cl = head(cls);
    const keys = head(cl);
    const body = tail(cl);
    return xanLetOk((mr(xanVcCaseSplitSts(keys, sv, sk, sts, null, null)))(br(xanVcEvalOverEsts(body, xanVcTagEnv(env, head(mr), null), genv, expK, null))), xanVcEvalCaseClauses(tail(cls), sv, sk, env, tail(mr), genv, expK, xanRevAppend(br, acc)));
  }
}

/** Partition a list of scrutinee states into those matching a case clause's keys and those falling through. */
function xanVcCaseSplitSts(keys, sv, sk, sts, macc, facc) {
  if ((sts === null)) {
    return cons(true, cons(reverse(macc), reverse(facc)));
  } else {
    return xanLetOk((r(xanVcCaseMatchKeys(keys, sv, sk, head(sts))))(), xanVcCaseSplitSts(keys, sv, sk, tail(sts), xanRevAppend(head(r), macc), xanRevAppend(tail(r), facc)));
  }
}

/** Dispatch symbolic case evaluation across every branch returned by evaluating the scrutinee. */
function xanVcEvalCaseBrs(cls, sbrs, env, genv, expK, acc) {
  if ((sbrs === null)) {
    return cons(true, reverse(acc));
  } else {
    const b = head(sbrs);
    if (al_truthy(xanValuesKindP(al_at(b, 1n)))) {
      return cons(null, "Multi-value (values ...) cannot be used as case scrutinee");
    } else {
      return xanLetOk((r(xanVcEvalCaseClauses(cls, al_at(b, 0n), al_at(b, 1n), env, [al_at(b, 2n)], genv, expK, null)))(), xanVcEvalCaseBrs(cls, tail(sbrs), env, genv, expK, xanRevAppend(r, acc)));
    }
  }
}

/** Dispatch symbolic match evaluation across every branch returned by evaluating the scrutinee. */
function xanVcEvalMatchBrs(cls, sbrs, env, genv, expK, acc) {
  if ((sbrs === null)) {
    return cons(true, reverse(acc));
  } else {
    const b = head(sbrs);
    if (al_truthy(xanValuesKindP(al_at(b, 1n)))) {
      return cons(null, "Multi-value (values ...) cannot be used as match scrutinee");
    } else {
      return xanLetOk((r(xanVcEvalMatchClauses(cls, al_at(b, 0n), al_at(b, 1n), env, [al_at(b, 2n)], new Map(), genv, expK, null)))(), xanVcEvalMatchBrs(cls, tail(sbrs), env, genv, expK, xanRevAppend(r, acc)));
    }
  }
}

/** Symbolically evaluate (cons h t), supporting typed `(pair A B)` construction as well as proper lists with vlen(cons) = vlen(t) + 1. */
function xanVcEvalConsBrs(brs, expK, acc) {
  if ((brs === null)) {
    return cons(true, reverse(acc));
  } else {
    const b = head(brs);
    const hid = nth(0n, al_at(b, 0n));
    const tid = nth(1n, al_at(b, 0n));
    const hk = nth(0n, al_at(b, 1n));
    const tk = nth(1n, al_at(b, 1n));
    const st = al_at(b, 2n);
    if ((pairp(expK) && al_eq(head(expK), sym("pair")))) {
      const ak = head(tail(expK));
      const bk = tail(tail(expK));
      if ((!(al_truthy(xanKindCompatP(xanStripUtd(hk), ak))))) {
        return cons(null, ("cons pair car type mismatch: expected " + String(ak) + ", got " + String(hk)));
      } else if ((!(al_truthy(xanKindCompatP(xanStripUtd(tk), bk))))) {
        return cons(null, ("cons pair cdr type mismatch: expected " + String(bk) + ", got " + String(tk)));
      } else {
        return xanLetOk((s0(
          (
            (al_eq(hk, sym("int")) && (al_eq(ak, sym("int")) || al_truthy(xanKindOptOrUnionHasIntP(ak))))
              ? xanVcProveRange(st, hid, xanFxMin(), xanFxMax(), "cons pair car i64 fix61")
              : cons(true, st)
          )
        ))(
          s1(
            (
              (al_eq(tk, sym("int")) && (al_eq(bk, sym("int")) || al_truthy(xanKindOptOrUnionHasIntP(bk))))
                ? xanVcProveRange(s0, tid, xanFxMin(), xanFxMax(), "cons pair cdr i64 fix61")
                : cons(true, s0)
            )
          )
        ), (() => {
          const ar = xanStApp(s1, "cons", sym("cons"), [hid, tid], expK);
          return xanVcEvalConsBrs(tail(brs), expK, cons([head(ar), expK, tail(ar)], acc));
        })());
      }
    } else if ((!al_truthy(xanListKindP(tk)))) {
      return xanErrCat("cons tail must be a list in verified function, got ", String(tk));
    } else if ((pairp(tk) &&
      al_eq(head(tk), sym("list")) &&
      (!(al_truthy(xanKindCompatP(xanStripUtd(hk), tail(tk))))))) {
      return cons(null, ("cons element type mismatch: expected " + String(tail(tk)) + ", got " + String(hk)));
    } else {
      const lk = (al_eq(tk, sym("empty-list")) ? cons(sym("list"), xanStripUtd(hk)) : (al_eq(tk, sym("list")) ? sym("list") : tk));
      return xanLetOk((s0(
        (
          (pairp(lk) &&
            al_eq(head(lk), sym("list")) &&
            (al_eq(tail(lk), sym("int")) || al_truthy(xanKindOptOrUnionHasIntP(tail(lk)))) &&
            al_eq(hk, sym("int")))
            ? xanVcProveRange(st, hid, xanFxMin(), xanFxMax(), "cons i64 element fix61")
            : cons(true, st)
        )
      ))(), (() => {
        const ar = xanStApp(s0, "cons", sym("cons"), [hid, tid], lk);
        const cid = head(ar);
        const l1 = xanStVlen(tail(ar), tid);
        const l2 = xanStVlen(tail(l1), cid);
        const s3 = xanStAddEqInt(tail(l2), xanLinSub(xanLinVar(head(l2)), xanLinAdd(xanLinVar(head(l1)), xanLinConst(1n))));
        return xanVcEvalConsBrs(tail(brs), expK, cons([cid, lk, s3], acc));
      })());
    }
  }
}

/**
 * Does the compiler emit a runtime check for a declared struct/ADT field type (on the generated accessor's return, the
 * constructor's parameter and the updater's new value)? Mirrors `xa-norm-type-in`: only a type parameter of the
 * declaration, `any`/`val`, `bool` and their `(? T)` forms erase to an unchecked code; every other field type is checked,
 * in generic declarations too (a concrete `i64`, `str`, `(list a)`, `(? i64)` or `(tuple ...)` field of `(G a)`).
 */
function xanFieldTypeGuardedP(ty, tps) {
  if (symbolp(ty)) {
    const s = stringDowncase(String(ty));
    return al_bool((!((!(member(ty, tps) === null)) ||
      al_equal(s, "any") ||
      al_equal(s, "val") ||
      al_equal(s, "t") ||
      al_equal(s, "nil") ||
      al_equal(s, "bool") ||
      al_equal(s, "boolean"))));
  } else if ((pairp(ty) &&
    al_truthy(xanProperListP(ty)) &&
    symbolp(head(ty)) &&
    (xanProperListLen(ty) === 2n) &&
    al_equal(stringDowncase(String(head(ty))), "?"))) {
    return xanFieldTypeGuardedP(head(tail(ty)), tps);
  } else {
    return true;
  }
}

/**
 * Per-field runtime-guard flags (`xan-field-type-guarded-p`) of a struct's or ADT variant's `(name . type)` field specs,
 * used for constructor/updater range assumptions, contract fail-closed checks and accessor trap events.
 */
function xanFieldGuards(fspecs, tps, acc) {
  if ((fspecs === null)) {
    return reverse(acc);
  } else {
    return xanFieldGuards(tail(fspecs), tps, cons(xanFieldTypeGuardedP(tail(head(fspecs)), tps), acc));
  }
}

/** ADT constructor call (C a1 ... ak) */
function xanVcEvalAdtCtor(cname, brs, genv, expK, acc) {
  if ((brs === null)) {
    return cons(true, reverse(acc));
  } else {
    const b = head(brs);
    const aids = al_at(b, 0n);
    const aks = al_at(b, 1n);
    const st = al_at(b, 2n);
    const vrec = xanGeVmap(genv).get(cname);
    const dname = al_at(vrec, 0n);
    const fspecs = al_at(vrec, 2n);
    const drec = xanGeDmap(genv).get(dname);
    const tps = al_at(drec, 0n);
    if (al_truthy(xanTypeMentionsFutureP(dname, xanGeSmap(genv), xanGeDmap(genv), new Map()))) {
      return cons(
        null,
        ("Verification error: ADT '" + String(dname) + "' contains future/(future T) and fails closed in pure verification")
      );
    } else if ((!(xanProperListLen(aids) === xanProperListLen(fspecs)))) {
      return xanErrCat("Arity mismatch in ADT constructor ", String(cname));
    } else {
      const tpSet = xanModBindSyms(tps, new Map());
      const initBind = (
        (pairp(expK) && al_eq(head(expK), sym("data")) && al_eq(head(tail(expK)), dname))
          ? xanBindTparams(tps, tail(tail(expK)), new Map())
          : new Map()
      );
      const ftys = xanExtractFieldTypes(fspecs, null);
      const ur = xanUnifyList(ftys, aks, tpSet, initBind);
      if ((head(ur) === null)) {
        return xanErrCat("Type mismatch in ADT constructor ", String(cname));
      } else {
        const tr = xanResolveTpArgs(tps, tail(ur), null);
        if ((head(tr) === null)) {
          return xanErrCat("Cannot infer type parameters for ADT constructor ", String(cname));
        } else {
          const targs = tail(tr);
          const tpBind = xanBindTparams(tps, targs, new Map());
          const fkr = xanVcFieldKinds(fspecs, xanGeSmap(genv), xanGeDmap(genv), tpBind, null);
          if (((head(fkr) === null) || (head(xanVcCheckArgKinds(aks, tail(fkr), cname)) === null))) {
            return xanErrCat("Field type mismatch in ADT constructor ", String(cname));
          } else {
            const rk = cons(sym("data"), cons(dname, targs));
            const gs = xanFieldGuards(fspecs, tps, null);
            const ar = xanStApp(st, ("ctor:" + String(cname)), cons(sym("ctor"), cname), aids, rk);
            const cid = head(ar);
            return xanLetOk((cchk(
              (
                al_eq(xanStMode(st), sym("off"))
                  ? xanVcContractGuardCheck(aks, tail(fkr), gs, cname)
                  : cons(true, null)
              )
            ))(
              se((al_truthy(xanAnyUtdP(aks)) ? xanStEvent(tail(ar), sym("ctor"), [cid]) : cons(true, tail(ar)))),
              brng(xanVcGuardIntArgs(aids, aks, tail(fkr), gs, xanFxMin(), xanFxMax(), xanStAddIntFacts(se, aids, aks), ("ADT " + String(cname) + " i64 field fix61")))
            ), (() => {
              const sr = xanStSizeof(brng, cid);
              const s2 = xanVcAddAdtSizeofEq(head(sr), aids, xanListMap(((k) => {
                return xanStripUtd(k);
              }), aks), tail(sr));
              return xanVcEvalAdtCtor(cname, tail(brs), genv, expK, cons([cid, rk, s2], acc));
            })());
          }
        }
      }
    }
  }
}

/**
 * Struct ops: make-S, S-f, S-with-f
 * Populate the struct-op lookup map with accessor ('get) and updater ('with) descriptors for a struct's fields.
 */
function xanBuildSopmapFields(sn, sstr, srec, fields, idx, m) {
  if ((fields === null)) {
    return m;
  } else {
    const f = head(fields);
    const fstr = stringDowncase(String(head(f)));
    const m1 = mapPut(m, stringToSymbol((sstr + "-" + fstr)), [sym("get"), sn, srec, idx, tail(f)]);
    const m2 = mapPut(m1, stringToSymbol((sstr + "-with-" + fstr)), [sym("with"), sn, srec, idx, tail(f)]);
    return xanBuildSopmapFields(sn, sstr, srec, tail(fields), al_wrap((idx + 1n)), m2);
  }
}

/** Map every symbol alias in a list to a shared descriptor value. */
function xanPutSymList(syms, val, m) {
  if ((syms === null)) {
    return m;
  } else {
    return xanPutSymList(tail(syms), val, mapPut(m, head(syms), val));
  }
}

/** Build the complete struct-op lookup table mapping make-S, S-f, and S-with-f to their descriptors. */
function xanBuildSopmap(snames, smap, m) {
  if ((snames === null)) {
    return m;
  } else {
    const sn = head(snames);
    const sstr = stringDowncase(String(sn));
    const srec = smap.get(sn);
    const __th_1 = m;
    const __th_2 = xanPutSymList(xanStructMakeSyms(sn), [sym("make"), sn, srec], __th_1);
    const __th_3 = xanBuildSopmapFields(sn, sstr, srec, al_at(srec, 1n), 0n, __th_2);
    return xanBuildSopmap(tail(snames), smap, __th_3);
  }
}

/** Return true if every field of a struct has integer kind 'int. */
function xanStructFieldsAllIntP(fspecs, smap, dmap) {
  if ((fspecs === null)) {
    return true;
  } else if (al_eq(xanTypeKind(tail(head(fspecs)), smap, dmap, null), sym("int"))) {
    return xanStructFieldsAllIntP(tail(fspecs), smap, dmap);
  } else {
    return null;
  }
}

/** Detect monomorphic 1..6-field all-i64 structs that the compiler stores as raw 64-bit integers instead of fix61. */
function xanStructIsRawI64P(srec, smap, dmap) {
  const tps = al_at(srec, 0n);
  const fspecs = al_at(srec, 1n);
  const nf = xanProperListLen(fspecs);
  return (
    (tps === null)
      ? ((nf >= 1n) ? ((nf <= 6n) ? xanStructFieldsAllIntP(fspecs, smap, dmap) : null) : null)
      : null
  );
}

/** Symbolically evaluate make-S, S-f, and S-with-f (lowering updaters to make-S), checking field types and int bounds. */
function xanVcEvalStructOp(sinfo, brs, genv, expK, acc) {
  if ((brs === null)) {
    return cons(true, reverse(acc));
  } else {
    const b = head(brs);
    const aids = al_at(b, 0n);
    const aks = al_at(b, 1n);
    const st = al_at(b, 2n);
    const kind = al_at(sinfo, 0n);
    const sn = al_at(sinfo, 1n);
    const srec = al_at(sinfo, 2n);
    const tps = al_at(srec, 0n);
    const fspecs = al_at(srec, 1n);
    const isRaw = xanStructIsRawI64P(srec, xanGeSmap(genv), xanGeDmap(genv));
    const intLo = (al_truthy(isRaw) ? xanI64RawMin() : xanFxMin());
    const intHi = (al_truthy(isRaw) ? xanI64RawMax() : xanFxMax());
    if (al_truthy(xanTypeMentionsFutureP(sn, xanGeSmap(genv), xanGeDmap(genv), new Map()))) {
      return cons(
        null,
        ("Verification error: struct '" + String(sn) + "' contains future/(future T) and fails closed in pure verification")
      );
    } else if (al_eq(kind, sym("make"))) {
      if ((!(xanProperListLen(aids) === xanProperListLen(fspecs)))) {
        return xanErrCat("Arity mismatch in make-", String(sn));
      } else {
        const tpSet = xanModBindSyms(tps, new Map());
        const initBind = (
          (pairp(expK) && al_eq(head(expK), sym("struct")) && al_eq(head(tail(expK)), sn))
            ? xanBindTparams(tps, tail(tail(expK)), new Map())
            : new Map()
        );
        const ftys = xanExtractFieldTypes(fspecs, null);
        const ur = xanUnifyList(ftys, aks, tpSet, initBind);
        if ((head(ur) === null)) {
          return xanErrCat("Type mismatch in make-", String(sn));
        } else {
          const tr = xanResolveTpArgs(tps, tail(ur), null);
          if ((head(tr) === null)) {
            return xanErrCat("Cannot infer type params for make-", String(sn));
          } else {
            const targs = tail(tr);
            const tpBind = xanBindTparams(tps, targs, new Map());
            const fkr = xanVcFieldKinds(fspecs, xanGeSmap(genv), xanGeDmap(genv), tpBind, null);
            if (((head(fkr) === null) || (head(xanVcCheckArgKinds(aks, tail(fkr), sn)) === null))) {
              return xanErrCat("Field type mismatch in make-", String(sn));
            } else {
              const rk = cons(sym("struct"), cons(sn, targs));
              const gs = xanFieldGuards(fspecs, tps, null);
              const ar = xanStApp(st, ("smake:" + String(sn)), cons(sym("smake"), sn), aids, rk);
              return xanLetOk((cchk(
                (
                  al_eq(xanStMode(st), sym("off"))
                    ? xanVcContractGuardCheck(aks, tail(fkr), gs, ("make-" + String(sn)))
                    : cons(true, null)
                )
              ))(
                se(
                  (
                    al_truthy(xanAnyUtdP(aks))
                      ? xanStEvent(tail(ar), sym("make"), [head(ar)])
                      : cons(true, tail(ar))
                  )
                ),
                brng(xanVcGuardIntArgs(aids, aks, tail(fkr), gs, intLo, intHi, xanStAddIntFacts(se, aids, aks), ("make-" + String(sn) + (al_truthy(isRaw) ? " i64 raw64" : " i64 fix61"))))
              ), xanVcEvalStructOp(sinfo, tail(brs), genv, expK, cons([head(ar), rk, brng], acc)));
            }
          }
        }
      }
    } else if (al_eq(kind, sym("get"))) {
      if ((!(xanProperListLen(aids) === 1n))) {
        return xanErrCat("Struct accessor expects 1 arg for ", String(sn));
      } else {
        const sk = xanStripUtd(nth(0n, aks));
        const sid = nth(0n, aids);
        const fidx = al_at(sinfo, 3n);
        const fty = al_at(sinfo, 4n);
        if ((!(pairp(sk) && al_eq(head(sk), sym("struct")) && al_eq(head(tail(sk)), sn)))) {
          return xanErrCat("Struct accessor type mismatch for ", String(sn));
        } else {
          const tpBind = xanBindTparams(tps, tail(tail(sk)), new Map());
          const fk = xanTypeKind(fty, xanGeSmap(genv), xanGeDmap(genv), tpBind);
          if ((fk === null)) {
            return cons(null, "Could not resolve struct field type");
          } else {
            const inContract = al_eq(xanStMode(st), sym("off"));
            const checked = (
              al_bool((tps === null)) &&
              (
                al_bool((!al_truthy(xanBoolOrOptBoolP(fk)))) &&
                (
                  al_bool((!al_truthy(xanOptKindP(fk)))) &&
                  (al_bool((!al_truthy(xanUnionKindP(fk)))) && al_bool((!al_truthy(xanTupleKindP(fk)))))
                )
              )
            );
            const fieldGuarded = xanFieldTypeGuardedP(fty, tps);
            const rk = ((al_truthy(checked) && (!al_truthy(inContract))) ? fk : xanUtdKind(fk));
            const ar = xanStApp(st, ("sget:" + String(sn) + ":" + String(fidx)), cons(sym("sget"), cons(sn, fidx)), [sid], fk);
            const gid = head(ar);
            const s1 = tail(ar);
            const mayTrap = al_or(
              xanUtdP(nth(0n, aks)),
              () => (al_truthy(fieldGuarded) ? al_bool((!al_truthy(isRaw))) : null)
            );
            return xanLetOk((s1e(
              (
                al_truthy(mayTrap)
                  ? xanStEvent(s1, cons(sym("acc"), (String(sn) + ":" + String(fidx))), [sid])
                  : cons(true, s1)
              )
            ))(), (() => {
              const s1b = (
                (al_truthy(checked) && al_eq(fk, sym("int")) && (!al_truthy(inContract)))
                  ? xanStAssumeRange(s1e, gid, intLo, intHi)
                  : s1e
              );
              const sd = (al_at(s1b, 1n)).get(sid);
              const s2 = (
                (al_eq(al_at(sd, 0n), sym("app")) &&
                  pairp(al_at(sd, 1n)) &&
                  al_eq(head(al_at(sd, 1n)), sym("smake")) &&
                  al_eq(tail(al_at(sd, 1n)), sn))
                  ? xanStAddTeq(s1b, gid, nth(fidx, al_at(sd, 2n)))
                  : s1b
              );
              return xanVcEvalStructOp(sinfo, tail(brs), genv, expK, cons([gid, rk, s2], acc));
            })());
          }
        }
      }
    } else if (al_eq(kind, sym("with"))) {
      if ((!(xanProperListLen(aids) === 2n))) {
        return xanErrCat("Struct updater expects 2 args for ", String(sn));
      } else {
        const sk = xanStripUtd(nth(0n, aks));
        const sid = nth(0n, aids);
        const vid = nth(1n, aids);
        const vk = nth(1n, aks);
        const fidx = al_at(sinfo, 3n);
        const fty = al_at(sinfo, 4n);
        if ((!(pairp(sk) && al_eq(head(sk), sym("struct")) && al_eq(head(tail(sk)), sn)))) {
          return xanErrCat("Struct updater type mismatch for ", String(sn));
        } else {
          const tpBind = xanBindTparams(tps, tail(tail(sk)), new Map());
          const fk = xanTypeKind(fty, xanGeSmap(genv), xanGeDmap(genv), tpBind);
          const fg = xanFieldTypeGuardedP(fty, tps);
          if (((fk === null) || (!(al_truthy(xanKindGuardCompatP(vk, fk, true)))))) {
            return xanErrCat("Struct updater value type mismatch for ", String(sn));
          } else {
            return xanLetOk((cchk(
              (
                al_eq(xanStMode(st), sym("off"))
                  ? xanVcContractGuardCheck([nth(0n, aks), vk], [sk, fk], [true, fg], (stringDowncase(String(sn)) + "-with-" + String(head(nth(fidx, fspecs)))))
                  : cons(true, null)
              )
            ))(
              se(
                (
                  (al_truthy(xanUtdP(nth(0n, aks))) || al_truthy(xanUtdP(vk)))
                    ? xanStEvent(st, cons(sym("with"), (String(sn) + ":" + String(fidx))), [sid, vid])
                    : cons(true, st)
                )
              ),
              brng(xanVcGuardIntArgs([vid], [vk], [fk], [fg], intLo, intHi, se, (String(sn) + "-with i64" + (al_truthy(isRaw) ? " raw64" : " fix61")))),
              fr(xanVcBuildUpdatedFields(sn, fspecs, tpBind, sid, fidx, vid, 0n, brng, genv, null))
            ), (() => {
              const fids = head(fr);
              const s1 = tail(fr);
              const ar = xanStApp(s1, ("smake:" + String(sn)), cons(sym("smake"), sn), fids, sk);
              return xanVcEvalStructOp(sinfo, tail(brs), genv, expK, cons([head(ar), sk, tail(ar)], acc));
            })());
          }
        }
      }
    } else {
      return cons(null, "Unknown struct op");
    }
  }
}

/** Build the field-ID vector for S-with-f(s, v) by projecting unchanged fields via sget and substituting v at fidx. */
function xanVcBuildUpdatedFields(sn, fspecs, tpBind, sid, fidx, vid, cur, st, genv, acc) {
  if ((fspecs === null)) {
    return cons(true, cons(reverse(acc), st));
  } else if ((cur === fidx)) {
    return xanVcBuildUpdatedFields(sn, tail(fspecs), tpBind, sid, fidx, vid, al_wrap((cur + 1n)), st, genv, cons(vid, acc));
  } else {
    const fk = xanTypeKind(tail(head(fspecs)), xanGeSmap(genv), xanGeDmap(genv), tpBind);
    if ((fk === null)) {
      return cons(null, "Could not resolve struct field type");
    } else {
      const ar = xanStApp(st, ("sget:" + String(sn) + ":" + String(cur)), cons(sym("sget"), cons(sn, cur)), [sid], fk);
      return xanVcBuildUpdatedFields(sn, tail(fspecs), tpBind, sid, fidx, vid, al_wrap((cur + 1n)), tail(ar), genv, cons(head(ar), acc));
    }
  }
}

/** Instantiate a monomorphic or polymorphic function signature against call-site argument and expected return kinds. */
function xanVcInstFnSig(sig, aks, expK, smap, dmap, fname) {
  const fnTps = al_at(sig, 8n);
  if ((fnTps === null)) {
    return cons(true, [al_at(sig, 1n), al_at(sig, 2n), null]);
  } else {
    const ptypes = al_at(sig, 9n);
    const retTy = al_at(sig, 10n);
    const tpSet = xanModBindSyms(fnTps, new Map());
    const ur0 = xanUnifyList(ptypes, aks, tpSet, new Map());
    if ((head(ur0) === null)) {
      return xanErrCat("Type mismatch in polymorphic call to ", String(fname));
    } else {
      const ur1 = ((!(expK === null)) ? xanUnifyOne(retTy, expK, tpSet, tail(ur0)) : ur0);
      if ((head(ur1) === null)) {
        return xanErrCat("Return type mismatch in polymorphic call to ", String(fname));
      } else {
        const tr = xanResolveTpArgs(fnTps, tail(ur1), null);
        if ((head(tr) === null)) {
          return xanErrCat("Cannot infer type parameters in call to ", String(fname));
        } else {
          const tpBind = xanBindTparams(fnTps, tail(tr), new Map());
          const pkr = xanTypedParamKindsIn(ptypes, smap, dmap, tpBind, null);
          const rk = xanTypeKind(retTy, smap, dmap, tpBind);
          if (((head(pkr) === null) || (rk === null))) {
            return xanErrCat("Could not instantiate polymorphic signature of ", String(fname));
          } else {
            return cons(true, [tail(pkr), rk, tpBind]);
          }
        }
      }
    }
  }
}

/**
 * Contracts never run, so a call inside a requires/ensures/decreases/law predicate must not lean on its parameter guards:
 * an unvalidated argument for a runtime-guarded (non-bool, non-any) parameter fails closed instead of being assumed.
 */
function xanVcContractGuardCheck(aks, pkinds, gs, fname) {
  if (((aks === null) || (pkinds === null) || (gs === null))) {
    return cons(true, null);
  } else if ((al_truthy(head(gs)) &&
    al_truthy(xanUtdP(head(aks))) &&
    (!(al_eq(head(pkinds), sym("any")))) &&
    (!al_truthy(xanBoolOrOptBoolP(head(pkinds)))))) {
    return cons(
      null,
      ("Contract calls " + String(fname) + " with an unvalidated argument for a runtime-guarded parameter; " + "contracts never run that guard, so the call is unmodeled (validate the value first)")
    );
  } else {
    return xanVcContractGuardCheck(tail(aks), tail(pkinds), tail(gs), fname);
  }
}

/** User Function Call Evaluator (Preconditions, Termination, IH / Non-Rec Inlining) */
function xanVcEvalFnCall(fname, brs, genv, expK, acc) {
  if ((brs === null)) {
    return cons(true, reverse(acc));
  } else {
    const b = head(brs);
    const aids = al_at(b, 0n);
    const aks = al_at(b, 1n);
    const st0 = al_at(b, 2n);
    const sig = xanGeTsigs(genv).get(fname);
    const pnames = al_at(sig, 0n);
    const formalRetK = al_at(sig, 2n);
    const reqs = al_at(sig, 3n);
    const ens = al_at(sig, 4n);
    const decs = al_at(sig, 5n);
    const isRec = al_at(sig, 6n);
    return xanLetOk((inst(xanVcInstFnSig(sig, aks, expK, xanGeSmap(genv), xanGeDmap(genv), fname)))(), (() => {
      const pkinds = al_at(inst, 0n);
      const rawRetK = al_at(inst, 1n);
      const retK = xanUnwrapSingleVal(rawRetK);
      const instTpBind = al_at(inst, 2n);
      const gCall = (
        xanGeFnmap(genv).has(fname)
          ? (() => {
            const dc = xanGeFnmap(genv).get(fname);
            const otctx = xanGeTctx(genv);
            const ntctx = [
              al_at(otctx, 0n),
              al_at(otctx, 1n),
              instTpBind,
              xanModBindSyms(al_at(dc, 10n), new Map()),
              xanModBindSyms(al_at(dc, 11n), new Map())
            ];
            return xanGeWithInline(genv, xanGeIdepth(genv), ntctx);
          })()
          : xanGeWithScope(genv, xanGeIdepth(genv), instTpBind)
      );
      const gs = xanSigParamGuards(sig);
      const retGuarded = (
        al_bool((!al_truthy(xanSigRetBareTparamP(sig)))) &&
        al_bool((!al_truthy(xanValuesKindP(formalRetK))))
      );
      const resK = xanUnwrapSingleVal(xanMarkPolyRetKind(al_at(sig, 10n), rawRetK, al_at(sig, 8n)));
      const inContract = al_eq(xanStMode(st0), sym("off"));
      const outK = ((al_truthy(inContract) && (!al_truthy(xanValuesKindP(resK)))) ? xanUtdKind(resK) : resK);
      return xanLetOk((tchk(xanVcCheckArgKinds(aks, pkinds, fname)))(
        cchk(
          (
            al_truthy(inContract)
              ? xanVcContractGuardCheck(aks, pkinds, xanSigParamGuardedP(sig), fname)
              : cons(true, null)
          )
        ),
        stA(xanVcGuardIntArgs(aids, aks, pkinds, gs, xanFxMin(), xanFxMax(), st0, ("call to " + String(fname) + " i64 arg fix61")))
      ), (() => {
        const cenv = xanVcBindCallEnv(pnames, aids, aks, pkinds, gs, new Map());
        return xanLetOk((st1r(xanVcProvePredsOnSt(reqs, cenv, xanStEvOff(stA), gCall, ("requires of " + String(fname)))))(), (() => {
          const st1 = xanStEvRestore(st1r, stA);
          if (al_eq(fname, xanGeCurFn(genv))) {
            return xanLetOk((s3r(
              (
                (!(xanGeCurDecs(genv) === null))
                  ? xanLetOk((mr(xanVcEvalMeasures(decs, cenv, xanStEvOff(st1), gCall, null)))(), (() => {
                    const argDecs = head(mr);
                    const s2 = tail(mr);
                    return xanLetOk((nn1(xanVcProveAllNonneg(xanGeCurDecs(genv), s2, "decreases current")))(nn2(xanVcProveAllNonneg(argDecs, nn1, "decreases recursive"))), xanVcProveLexDec(xanGeCurDecs(genv), argDecs, nn2));
                  })())
                  : xanVcProveAdtDec(xanGeCurAdts(genv), aids, st1)
              )
            ))(), (() => {
              const s3 = xanStEvRestore(s3r, st1);
              const ar = xanStApp(s3, ("fn:" + String(fname)), cons(sym("fn"), fname), aids, retK);
              const rid = head(ar);
              return xanLetOk((s4e(xanStEvent(tail(ar), cons(sym("call"), String(fname)), aids)))(), (() => {
                const s4 = (al_truthy(inContract) ? s4e : (al_eq(xanUnwrapSingleVal(formalRetK), sym("int")) ? xanStAssumeRange(s4e, rid, xanFxMin(), xanFxMax()) : ((al_truthy(retGuarded) && al_truthy(xanTupleKindP(resK))) ? xanStAssumeTupleLen(s4e, rid, resK) : s4e)));
                const ihEnv = mapPut(cenv, sym("result"), cons(rid, resK));
                return xanLetOk((ihr(xanVcAssumePreds((al_truthy(inContract) ? null : ens), ihEnv, [xanStEvOff(s4)], gCall)))(), xanVcEvalFnCall(fname, tail(brs), genv, expK, xanRevAppend(xanVcStsToBrs(xanStEvRestoreList(ihr, s4, null), rid, outK, null), acc)));
              })());
            })());
          } else if (((!al_truthy(isRec)) && (xanGeIdepth(genv) < 4n) && xanGeFnmap(genv).has(fname))) {
            const d = xanGeFnmap(genv).get(fname);
            const genvIn = xanGeWithInline(gCall, al_wrap((xanGeIdepth(genv) + 1n)), xanGeTctx(gCall));
            return xanLetOk((ir(xanVcEvalProgn(al_at(d, 9n), cenv, st1, genvIn, retK)))(gr(xanVcGuardRetBrs(ir, retK, retGuarded, null))), xanVcEvalFnCall(fname, tail(brs), genv, expK, xanRevAppend(gr, acc)));
          } else {
            const ar = xanStApp(st1, ("fn:" + String(fname)), cons(sym("fn"), fname), aids, retK);
            const rid = head(ar);
            return xanLetOk((s2e(xanStEvent(tail(ar), cons(sym("call"), String(fname)), aids)))(), (() => {
              const s2 = (al_truthy(inContract) ? s2e : (al_eq(xanUnwrapSingleVal(formalRetK), sym("int")) ? xanStAssumeRange(s2e, rid, xanFxMin(), xanFxMax()) : ((al_truthy(retGuarded) && al_truthy(xanTupleKindP(resK))) ? xanStAssumeTupleLen(s2e, rid, resK) : s2e)));
              const eEnv = mapPut(cenv, sym("result"), cons(rid, resK));
              return xanLetOk((er(xanVcAssumePreds((al_truthy(inContract) ? null : ens), eEnv, [xanStEvOff(s2)], gCall)))(), xanVcEvalFnCall(fname, tail(brs), genv, expK, xanRevAppend(xanVcStsToBrs(xanStEvRestoreList(er, s2, null), rid, outK, null), acc)));
            })());
          }
        })());
      })());
    })());
  }
}

/**
 * Allocate fresh symbolic variables for a function's or lambda's parameters with per-param runtime-guard flags;
 * unguarded (bare lambda) and bool/(? bool) parameters are bound as unvalidated (utd) without fix61/tuple assumptions.
 */
function xanVcAllocParamsG(pnames, pkinds, pguards, idx, st, env, pids, adtPs, boundI64P) {
  if ((pnames === null)) {
    return [st, env, reverse(pids), reverse(adtPs)];
  } else {
    const pn = head(pnames);
    const pk = head(pkinds);
    const pg = (pairp(pguards) ? head(pguards) : true);
    const nextPgs = (pairp(pguards) ? tail(pguards) : null);
    const ar = xanStAllocFresh(st, [sym("var"), String(pn), xanStripUtd(pk)]);
    const vid = head(ar);
    const s1 = ((al_truthy(pg) && al_truthy(boundI64P) && al_eq(pk, sym("int"))) ? xanStAssumeRange(tail(ar), vid, xanFxMin(), xanFxMax()) : ((al_truthy(pg) && al_truthy(xanTupleKindP(pk))) ? xanStAssumeTupleLen(tail(ar), vid, pk) : tail(ar)));
    const bk = ((!al_truthy(pg)) ? xanUtdKind(pk) : ((al_truthy(xanBoolOrOptBoolP(pk)) || al_truthy(xanKindHasAnyP(pk))) ? xanUtdKind(pk) : pk));
    const nadt = (
      (al_truthy(pg) && pairp(pk) && al_eq(head(pk), sym("data")))
        ? cons(cons(idx, vid), adtPs)
        : adtPs
    );
    return xanVcAllocParamsG(tail(pnames), tail(pkinds), nextPgs, al_wrap((idx + 1n)), s1, mapPut(env, pn, cons(vid, bk)), cons(vid, pids), nadt, boundI64P);
  }
}

/**
 * Allocate fresh symbolic variables for a function's parameters, assuming fix61 bounds on i64 and exact vlen on tuples;
 * `bool` and `(? bool)` parameters are never canonicalized at entry, so they are bound as unvalidated (V-04/H2).
 */
function xanVcAllocParams(pnames, pkinds, idx, st, env, pids, adtPs, boundI64P) {
  return xanVcAllocParamsG(pnames, pkinds, null, idx, st, env, pids, adtPs, boundI64P);
}

/**
 * Discharge return compatibility and fix61 bounds across all slots of a multi-value (values T1 ... TN) return.
 * Only guarded lambda `-> (values ...)` may promote `(utd . int)` via its runtime slot guard (a logged or justified 'fix
 * trap event; any other checked slot's guard on an unvalidated value is a trap event too); unguarded
 * `def -> (values ...)` rejects unvalidated slots.
 */
function xanVcCheckValuesRetRanges(aids, aks, rks, guardedRetP, st, nm) {
  if (((aids === null) && (rks === null))) {
    return cons(true, st);
  } else if (((aids === null) || (rks === null))) {
    return cons(null, ("Return values arity mismatch in " + nm));
  } else {
    const aid = head(aids);
    const ak = head(aks);
    const rk = head(rks);
    if ((!(al_truthy(xanKindGuardCompatP(ak, rk, null))))) {
      return cons(
        null,
        ("Return values slot type mismatch in " + nm + ": expected " + String(rk) + ", got " + String(ak))
      );
    } else if ((al_truthy(xanKindOptOrUnionHasIntP(rk)) && al_truthy(xanUtdP(ak)))) {
      return cons(null, ("Unvalidated value cannot be returned as " + String(rk) + " in " + nm));
    } else if (((guardedRetP === null) && al_truthy(xanUtdP(ak)))) {
      return cons(null, ("Unvalidated value cannot be returned in unguarded (values ...) slot in " + nm));
    } else {
      return xanLetOk((s1(
        ((al_truthy(guardedRetP) && al_eq(rk, sym("int")) && al_truthy(xanUtdP(ak))) ? xanLetOk((se(xanStEvent(st, sym("fix"), [aid])))(), cons(true, xanStAssumeRange(se, aid, xanFxMin(), xanFxMax()))) : ((al_truthy(guardedRetP) &&
          al_truthy(xanUtdP(ak)) &&
          (!(al_eq(rk, sym("any")))) &&
          (!al_truthy(xanBoolOrOptBoolP(rk)))) ? xanStEvent(st, xanEvGuardKind(rk), [aid]) : ((al_eq(ak, sym("int")) && (al_eq(rk, sym("int")) || al_truthy(xanKindOptOrUnionHasIntP(rk)))) ? xanVcProveRange(st, aid, xanFxMin(), xanFxMax(), ("return values i64 fix61 in " + nm)) : cons(true, st))))
      ))(), xanVcCheckValuesRetRanges(tail(aids), tail(aks), tail(rks), guardedRetP, s1, nm));
    }
  }
}

/** Check return type, fix61 return bounds and ensures on every exit branch; rejects ensures on multi-value returns. */
function xanVcCheckEnsuresOnBrs(brs, retK, ens, baseEnv, genv, nm, vcAcc, certAcc) {
  if ((brs === null)) {
    return cons(true, cons(vcAcc, certAcc));
  } else {
    const b = head(brs);
    const rid = al_at(b, 0n);
    const rk = al_at(b, 1n);
    const st = al_at(b, 2n);
    const effRet = xanUnwrapSingleVal(retK);
    const guardedRetP = al_bool((!al_truthy(xanValuesKindP(retK))));
    return xanLetOk((stR(xanVcCheckRetValue(rid, rk, retK, guardedRetP, st, String(nm))))(), (
      (ens === null)
        ? xanVcCheckEnsuresOnBrs(tail(brs), retK, ens, baseEnv, genv, nm, al_wrap((vcAcc + al_at(stR, 6n))), al_wrap((certAcc + al_at(stR, 7n))))
        : (
          al_truthy(xanMultiValuesKindP(effRet))
            ? cons(
              null,
              ("Verification error in " + String(nm) + ": ensures is not supported on multi-value (values ...) return")
            )
            : (() => {
              const resEnvK = ((al_truthy(xanOptKindP(effRet)) &&
                (al_eq(rk, sym("null")) || al_truthy(xanNonnullValidatedKindP(rk)))) ? rk : ((al_truthy(xanUnionKindP(effRet)) && (!al_truthy(xanUtdP(rk)))) ? rk : effRet));
              const eenv = mapPut(baseEnv, sym("result"), cons(rid, resEnvK));
              return xanLetOk((sf(xanVcProvePredsOnSt(ens, eenv, xanStEvOff(stR), genv, ("ensures in " + String(nm)))))(), xanVcCheckEnsuresOnBrs(tail(brs), retK, ens, baseEnv, genv, nm, al_wrap((vcAcc + al_at(sf, 6n))), al_wrap((certAcc + al_at(sf, 7n)))));
            })()
        )
    ));
  }
}

/** Progressively assume requires predicates across (env . state) pairs while narrowing non-null (? T) vars. */
function xanVcAssumePredsEsts(preds, ests, genv) {
  if ((preds === null)) {
    return cons(true, ests);
  } else {
    return xanLetOk((r(xanVcCondMapEsts(head(preds), ests, genv, null, null)))(), xanVcAssumePredsEsts(tail(preds), head(r), genv));
  }
}

/**
 * Evaluate a function's own `requires` clauses as a contract (mode 'off: no guard is assumed and no trap event is
 * logged, since compiled code never runs them), then reset every resulting (env . state) pair to an empty trap-event log
 * in normal mode, so the body (or each --equiv-orig pass) starts from the facts alone and never from a requires event.
 */
function xanVcAssumeRequiresEsts(reqs, env0, st, genv) {
  return xanLetOk((ests(xanVcAssumePredsEsts(reqs, [cons(env0, xanStEvOff(st))], genv)))(), cons(true, xanStEvResetEsts(ests, null)));
}

/** Verify a single typed defun -> (cons t (vec has-spec vc-cnt cert-cnt)) | (cons nil err) */
function xanVcVerifyTypedDefun(d, sig, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, normAmap) {
  const nm = al_at(d, 0n);
  const pnames = al_at(sig, 0n);
  const pkinds = al_at(sig, 1n);
  const retK = al_at(sig, 2n);
  const reqs = al_at(sig, 3n);
  const ens = al_at(sig, 4n);
  const decs = al_at(sig, 5n);
  const isRec = al_at(sig, 6n);
  const inMut = al_at(sig, 7n);
  const fnTps = al_at(d, 10n);
  const fnEps = al_at(d, 11n);
  const bnd = xanModBindSyms(pnames, new Map());
  const ebnd = mapPut(bnd, sym("result"), true);
  const cCalls = xanCollectCallsList(reqs, fnmap, bnd, xanCollectCallsList(ens, fnmap, ebnd, xanCollectCallsList(decs, fnmap, bnd, null)));
  if ((al_truthy(isRec) && al_truthy(inMut))) {
    return cons(
      null,
      ("Verification error in " + String(nm) + ": mutually recursive typed function is not supported")
    );
  } else if ((al_truthy(isRec) && (decs === null) && (!al_truthy(xanHasAdtKindP(pkinds))))) {
    return cons(
      null,
      ("Verification error in " + String(nm) + ": recursive typed function requires (decreases ...) or ADT structural param")
    );
  } else if (al_truthy(member(nm, cCalls))) {
    return cons(
      null,
      ("Verification error in " + String(nm) + ": function cannot call itself (or mutual cycle) inside requires/ensures/decreases")
    );
  } else {
    const st0 = xanStInit();
    const pv = xanVcAllocParams(pnames, pkinds, 0n, st0, new Map(), null, null, true);
    const st1 = al_at(pv, 0n);
    const env0 = al_at(pv, 1n);
    const pids = al_at(pv, 2n);
    const adtPs = al_at(pv, 3n);
    const tpBind = ((fnTps === null) ? null : xanBindFnTparams(fnTps, new Map()));
    const tctx = [tmap, normAmap, tpBind, xanModBindSyms(fnTps, new Map()), xanModBindSyms(fnEps, new Map())];
    const gCt = [smap, dmap, vmap, fnmap, tsigs, cg, null, pids, null, adtPs, 0n, sopmap, tctx];
    const g0 = [smap, dmap, vmap, fnmap, tsigs, cg, nm, pids, null, adtPs, 0n, sopmap, tctx];
    return xanLetOk((reqEsts(xanVcAssumeRequiresEsts(reqs, env0, st1, gCt)))(), (
      (reqEsts === null)
        ? cons(
          null,
          ("Verification error in " + String(nm) + ": requires precondition is unsatisfiable (vacuous contract rejected)")
        )
        : xanVcVerifyDefunOnReqSts(d, sig, reqEsts, g0, gCt, decs, ens, retK, 0n, 0n)
    ));
  }
}

/** Return true if any parameter kind in a list is an ADT ('data) eligible for structural recursion. */
function xanHasAdtKindP(ks) {
  if ((ks === null)) {
    return null;
  } else if ((pairp(head(ks)) && al_eq(head(head(ks)), sym("data")))) {
    return true;
  } else {
    return xanHasAdtKindP(tail(ks));
  }
}

/** Evaluate entry decreases measures, symbolically run a defun body, and prove ensures over each requires branch. */
function xanVcVerifyDefunOnReqSts(d, sig, reqEsts, g0, gCt, decs, ens, retK, vcAcc, certAcc) {
  if ((reqEsts === null)) {
    return cons(
      true,
      [
        (
          al_bool((!(al_at(sig, 3n) === null))) ||
          (al_bool((!(ens === null))) || al_bool((!(decs === null))))
        ),
        vcAcc,
        certAcc
      ]
    );
  } else {
    const nm = al_at(d, 0n);
    const es = head(reqEsts);
    const env0 = head(es);
    const st = tail(es);
    return xanLetOk((mr(
      (
        (!(decs === null))
          ? xanVcEvalMeasures(decs, env0, xanStEvOff(st), gCt, null)
          : cons(true, cons(null, st))
      )
    ))(
      stM0(
        (
          (decs === null)
            ? cons(true, tail(mr))
            : xanVcProveEntryMeasures(decs, env0, tail(mr), gCt, nm)
        )
      ),
      stM(cons(true, xanStEvRestore(stM0, st)))
    ), (() => {
      const curDecs = head(mr);
      const g1 = [
        al_at(g0, 0n),
        al_at(g0, 1n),
        al_at(g0, 2n),
        al_at(g0, 3n),
        al_at(g0, 4n),
        al_at(g0, 5n),
        al_at(g0, 6n),
        al_at(g0, 7n),
        curDecs,
        al_at(g0, 9n),
        0n,
        al_at(g0, 11n),
        al_at(g0, 12n)
      ];
      return xanLetOk((br(xanVcEvalProgn(al_at(d, 9n), env0, stM, g1, retK)))(er(xanVcCheckEnsuresOnBrs(br, retK, ens, env0, gCt, nm, 0n, 0n))), xanVcVerifyDefunOnReqSts(d, sig, tail(reqEsts), g0, gCt, decs, ens, retK, al_wrap((vcAcc + head(er))), al_wrap((certAcc + tail(er)))));
    })());
  }
}

/**
 * Safety check for untyped pure functions (strict fail-closed whitelist: rejects trapping ops,
 * unproved arithmetic/vec/fx ops, bare nullary ADTs, non-values bind, non-exhaustive match,
 * recursion, and calls to typed/contracted functions)
 * Remove shadowed variable names from the untyped safety checker's constant-vector environment.
 */
function xanDelSyms(syms, env) {
  if ((syms === null)) {
    return env;
  } else {
    return xanDelSyms(tail(syms), mapDel(env, head(syms)));
  }
}

/** Recognize a constant (f64 <number>) literal form in the untyped safety checker. */
function xanUntypedF64LitP(e) {
  return (
    pairp(e)
      ? (
        al_truthy(xanProperListP(e))
          ? (
            al_eq(head(e), sym("f64")) &&
            (al_bool((xanProperListLen(tail(e)) === 1n)) && numberp(head(tail(e))))
          )
          : null
      )
      : null
  );
}

/** Verify a compile-time constant vector element satisfies its typed-vector domain in untyped code. */
function xanUntypedElemConstOkP(vt, e) {
  if (al_eq(vt, sym("u8vec"))) {
    return (numberp(e) && (al_bool((e >= 0n)) && al_bool((e <= 255n))));
  } else if (al_eq(vt, sym("i32vec"))) {
    return (numberp(e) && (al_bool((e >= xanI32Min())) && al_bool((e <= xanI32Max()))));
  } else if (al_eq(vt, sym("i64vec"))) {
    return (numberp(e) && (al_bool((e >= xanI64RawMin())) && al_bool((e <= xanI64RawMax()))));
  } else if ((al_eq(vt, sym("f32vec")) || al_eq(vt, sym("f64vec")))) {
    return (numberp(e) ? true : xanUntypedF64LitP(e));
  } else {
    return null;
  }
}

/** Verify every constant element in a literal list fits its target typed-vector domain. */
function xanUntypedElemListOkP(vt, xs) {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(xanUntypedElemConstOkP(vt, head(xs)))) {
    return xanUntypedElemListOkP(vt, tail(xs));
  } else {
    return null;
  }
}

/** Return true if a literal is an integer within signed 61-bit fixnum bounds. */
function xanUntypedIsFxLit(x) {
  return (numberp(x) && (al_bool((x >= xanFxMin())) && al_bool((x <= xanFxMax()))));
}

/** Check that every argument in a list is a provably safe integer-constant expression. */
function xanUntypedIntConstListP(xs) {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(xanUntypedIntConstExprP(head(xs)))) {
    return xanUntypedIntConstListP(tail(xs));
  } else {
    return null;
  }
}

/** Check that an untyped arithmetic expression consists solely of integer constants with non-zero divisors. */
function xanUntypedIntConstExprP(e) {
  if (numberp(e)) {
    return true;
  } else if ((pairp(e) && al_truthy(xanProperListP(e)) && symbolp(head(e)))) {
    const hd = head(e);
    const args = tail(e);
    const alen = xanProperListLen(tail(e));
    if (((al_eq(hd, sym("+")) || al_eq(hd, sym("*"))) && (alen >= 2n))) {
      return xanUntypedIntConstListP(args);
    } else if ((al_eq(hd, sym("-")) && ((alen === 1n) || (alen === 2n)))) {
      return xanUntypedIntConstListP(args);
    } else if (((al_eq(hd, sym("/")) || al_eq(hd, sym("mod"))) &&
      (alen === 2n) &&
      numberp(nth(1n, args)) &&
      (!(nth(1n, args) === 0n)))) {
      return xanUntypedIntConstExprP(nth(0n, args));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Verify that a fixnum operation in untyped code operates on constant fixnums with no overflow or div-by-zero. */
function xanUntypedFxConstOkP(op, args) {
  if ((!(xanProperListLen(args) === 2n))) {
    return null;
  } else {
    const a = nth(0n, args);
    const b = nth(1n, args);
    if ((!(al_truthy(xanUntypedIsFxLit(a)) && al_truthy(xanUntypedIsFxLit(b))))) {
      return null;
    } else if (al_eq(op, sym("fx+"))) {
      return xanUntypedIsFxLit((a + b));
    } else if (al_eq(op, sym("fx-"))) {
      return xanUntypedIsFxLit((a - b));
    } else if (al_eq(op, sym("fx*"))) {
      return xanUntypedIsFxLit((a * b));
    } else if (al_eq(op, sym("fx/"))) {
      return ((!(b === 0n)) ? xanUntypedIsFxLit(al_div(a, b)) : null);
    } else if (al_eq(op, sym("fxmod"))) {
      return ((!(b === 0n)) ? xanUntypedIsFxLit(al_mod(a, b)) : null);
    } else if ((al_eq(op, sym("fx<")) ||
      al_eq(op, sym("fx<=")) ||
      al_eq(op, sym("fx>")) ||
      al_eq(op, sym("fx>=")) ||
      al_eq(op, sym("fx=")) ||
      al_eq(op, sym("fxand")) ||
      al_eq(op, sym("fxor")) ||
      al_eq(op, sym("fxxor")))) {
      return true;
    } else if (al_eq(op, sym("fxshl"))) {
      return ((b >= 0n) ? ((b <= 60n) ? xanUntypedIsFxLit((a * xanPow2Loop(b, 1n))) : null) : null);
    } else if (al_eq(op, sym("fxshr"))) {
      return (al_bool((b >= 0n)) && al_bool((b <= 60n)));
    } else {
      return null;
    }
  }
}

/** Recognize any i64-vec-*, i32-vec-*, u8-vec-*, f32-vec-*, or f64-vec-* operator name. */
function xanIsTypedVecOpP(hd) {
  const s = stringDowncase(String(hd));
  return al_or(
    xanStrStartsWithP(s, "i64-vec-"),
    () => al_or(
      xanStrStartsWithP(s, "i32-vec-"),
      () => al_or(
        xanStrStartsWithP(s, "u8-vec-"),
        () => al_or(xanStrStartsWithP(s, "f32-vec-"), () => xanStrStartsWithP(s, "f64-vec-"))
      )
    )
  );
}

/** Returns (cons vec-kind len) or nil */
/** @param {ReadonlyMap<string, unknown>} env */
function xanUntypedConstVecInfo(expr, env) {
  if (symbolp(expr)) {
    return al_map_get_or(env, expr, null);
  } else if ((pairp(expr) && al_truthy(xanProperListP(expr)) && symbolp(head(expr)))) {
    const hd = head(expr);
    const args = tail(expr);
    if (((al_eq(hd, sym("i64-vec-make")) ||
        al_eq(hd, sym("i32-vec-make")) ||
        al_eq(hd, sym("u8-vec-make")) ||
        al_eq(hd, sym("f32-vec-make")) ||
        al_eq(hd, sym("f64-vec-make"))) &&
      (xanProperListLen(args) === 2n))) {
      const vt = (() => {
        switch (hd) {
          case sym("i64-vec-make"):
          {
            return sym("i64vec");
          }
          case sym("i32-vec-make"):
          {
            return sym("i32vec");
          }
          case sym("u8-vec-make"):
          {
            return sym("u8vec");
          }
          case sym("f32-vec-make"):
          {
            return sym("f32vec");
          }
          default:
          {
            return sym("f64vec");
          }
        }
      })();
      const n = nth(0n, args);
      const v = nth(1n, args);
      if ((numberp(n) &&
        (n >= 0n) &&
        (n <= xanVcVecCapFor(vt)) &&
        al_truthy(xanUntypedElemConstOkP(vt, v)))) {
        return cons(vt, n);
      } else {
        return null;
      }
    } else if (((al_eq(hd, sym("i64-vec-set")) ||
        al_eq(hd, sym("i32-vec-set")) ||
        al_eq(hd, sym("u8-vec-set")) ||
        al_eq(hd, sym("f32-vec-set")) ||
        al_eq(hd, sym("f64-vec-set"))) &&
      (xanProperListLen(args) === 3n))) {
      const want = (() => {
        switch (hd) {
          case sym("i64-vec-set"):
          {
            return sym("i64vec");
          }
          case sym("i32-vec-set"):
          {
            return sym("i32vec");
          }
          case sym("u8-vec-set"):
          {
            return sym("u8vec");
          }
          case sym("f32-vec-set"):
          {
            return sym("f32vec");
          }
          default:
          {
            return sym("f64vec");
          }
        }
      })();
      const vi = xanUntypedConstVecInfo(head(args), env);
      if (((!(vi === null)) && al_eq(head(vi), want))) {
        return vi;
      } else {
        return null;
      }
    } else if (((al_eq(hd, sym("i64-vec-from-list")) ||
        al_eq(hd, sym("i32-vec-from-list")) ||
        al_eq(hd, sym("u8-vec-from-list")) ||
        al_eq(hd, sym("f32-vec-from-list")) ||
        al_eq(hd, sym("f64-vec-from-list"))) &&
      (xanProperListLen(args) === 1n))) {
      const vt = (() => {
        switch (hd) {
          case sym("i64-vec-from-list"):
          {
            return sym("i64vec");
          }
          case sym("i32-vec-from-list"):
          {
            return sym("i32vec");
          }
          case sym("u8-vec-from-list"):
          {
            return sym("u8vec");
          }
          case sym("f32-vec-from-list"):
          {
            return sym("f32vec");
          }
          default:
          {
            return sym("f64vec");
          }
        }
      })();
      const a = head(args);
      const els = ((pairp(a) && al_eq(head(a), sym("quote")) && al_truthy(xanProperListP(head(tail(a))))) ? head(tail(a)) : ((pairp(a) && al_eq(head(a), sym("list")) && al_truthy(xanProperListP(tail(a)))) ? tail(a) : sym("bad")));
      if (((!(al_eq(els, sym("bad")))) &&
        (xanProperListLen(els) <= xanVcVecCapFor(vt)) &&
        al_truthy(xanUntypedElemListOkP(vt, els)))) {
        return cons(vt, xanProperListLen(els));
      } else {
        return null;
      }
    } else if (((al_eq(hd, sym("i32-vec-add")) ||
        al_eq(hd, sym("f32-vec-add")) ||
        al_eq(hd, sym("f64-vec-add"))) &&
      (xanProperListLen(args) === 2n))) {
      const want = (() => {
        switch (hd) {
          case sym("i32-vec-add"):
          {
            return sym("i32vec");
          }
          case sym("f32-vec-add"):
          {
            return sym("f32vec");
          }
          default:
          {
            return sym("f64vec");
          }
        }
      })();
      const v1 = xanUntypedConstVecInfo(nth(0n, args), env);
      const v2 = xanUntypedConstVecInfo(nth(1n, args), env);
      if (((!(v1 === null)) &&
        (!(v2 === null)) &&
        al_eq(head(v1), want) &&
        al_eq(head(v2), want) &&
        (tail(v1) === tail(v2)))) {
        return v1;
      } else {
        return null;
      }
    } else if (((al_eq(hd, sym("f32-vec-scale")) || al_eq(hd, sym("f64-vec-scale"))) &&
      (xanProperListLen(args) === 2n))) {
      const want = (al_eq(hd, sym("f32-vec-scale")) ? sym("f32vec") : sym("f64vec"));
      const vi = xanUntypedConstVecInfo(nth(0n, args), env);
      const k = nth(1n, args);
      if (((!(vi === null)) && al_eq(head(vi), want) && al_truthy(xanUntypedF64LitP(k)))) {
        return vi;
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Require untyped match expressions to include at least one unguarded irrefutable catch-all clause. */
function xanUntypedMatchHasCatchallP(cls, vmap) {
  if ((cls === null)) {
    return null;
  } else {
    const sr = xanSplitMatchClause(head(cls));
    if ((al_truthy(al_at(sr, 0n)) &&
      (!(al_truthy(al_at(sr, 2n)))) &&
      al_truthy(xanPatIrrefutableP(al_at(sr, 1n), vmap)))) {
      return true;
    } else {
      return xanUntypedMatchHasCatchallP(tail(cls), vmap);
    }
  }
}

/** Run the fail-closed untyped safety whitelist across a sequence of expressions. */
function xanUntypedSafetyList(xs, bvars, env, tsigs, vmap, sopmap, fnmap, ctx) {
  if ((xs === null)) {
    return cons(true, null);
  } else {
    return xanLetOk((r(xanUntypedSafetyExpr(head(xs), bvars, env, tsigs, vmap, sopmap, fnmap, ctx)))(), xanUntypedSafetyList(tail(xs), bvars, env, tsigs, vmap, sopmap, fnmap, ctx));
  }
}

/** Audit untyped let/let* /par-let bindings while tracking statically known constant-vector lengths. */
function xanUntypedSafetyBinds(bs, bvars, outBvars, env, outEnv, seqP, tsigs, vmap, sopmap, fnmap, ctx) {
  if ((bs === null)) {
    return cons(true, cons(outBvars, outEnv));
  } else {
    const b = head(bs);
    const lp = xanLetLhsParts(head(b));
    const nm = head(lp);
    const ty = tail(lp);
    const rhs = head(tail(b));
    const curBv = (al_truthy(seqP) ? outBvars : bvars);
    const curEnv = (al_truthy(seqP) ? outEnv : env);
    return xanLetOk((r(xanUntypedSafetyExpr(rhs, curBv, curEnv, tsigs, vmap, sopmap, fnmap, ctx)))(), (() => {
      const vi = xanUntypedConstVecInfo(rhs, curEnv);
      const want = (al_truthy(ty) ? xanTypeKind(ty, null, null, null) : null);
      const got = ((!(vi === null)) ? head(vi) : (stringp(rhs) ? sym("str") : (((rhs === null) || al_eq(rhs, true)) ? sym("bool") : (al_truthy(xanUntypedIntConstExprP(rhs)) ? sym("int") : null))));
      const nbv = mapPut(outBvars, nm, true);
      const nenv = ((!(vi === null)) ? mapPut(outEnv, nm, vi) : mapDel(outEnv, nm));
      if ((al_truthy(ty) &&
        (!(al_eq(want, sym("any")) ||
          (al_truthy(want) && al_truthy(got) && al_truthy(xanKindCompatP(got, want))))))) {
        return cons(null, ("Cannot verify typed let binding " + String(nm) + " in untyped " + ctx));
      } else {
        return xanUntypedSafetyBinds(tail(bs), bvars, nbv, env, nenv, seqP, tsigs, vmap, sopmap, fnmap, ctx);
      }
    })());
  }
}

/** Strict fail-closed safety checker for untyped pure functions, rejecting trapping ops, recursion, and typed-callee calls. */
function xanUntypedSafetyExpr(expr, bvars, env, tsigs, vmap, sopmap, fnmap, ctx) {
  if ((numberp(expr) || stringp(expr) || (expr === null) || al_eq(expr, true) || vecp(expr))) {
    return cons(true, null);
  } else if (symbolp(expr)) {
    if (bvars.has(expr)) {
      return cons(true, null);
    } else if (vmap.has(expr)) {
      return cons(
        null,
        ("Safety error in untyped " + ctx + ": nullary/ADT constructor '" + String(expr) + "' cannot be used bare in expression position")
      );
    } else {
      return cons(
        null,
        ("Safety error in untyped " + ctx + ": unbound or unverified symbol '" + String(expr) + "'")
      );
    }
  } else if ((!pairp(expr))) {
    return cons(null, ("Safety error in untyped " + ctx + ": unsupported literal value"));
  } else if ((!al_truthy(xanProperListP(expr)))) {
    return cons(null, ("Safety error in untyped " + ctx + ": improper list expression"));
  } else {
    const hd = head(expr);
    const args = tail(expr);
    const alen = xanProperListLen(args);
    if ((al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")))) {
      return cons(true, null);
    } else if (al_eq(hd, sym("__xan_float"))) {
      return cons(null, ("Safety error in untyped " + ctx + ": unsupported float literal syntax in Alien"));
    } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*")))) {
      return xanLetOk((br(xanUntypedSafetyBinds(head(args), bvars, bvars, env, env, al_eq(hd, sym("let*")), tsigs, vmap, sopmap, fnmap, ctx)))(), xanUntypedSafetyList(tail(args), head(br), tail(br), tsigs, vmap, sopmap, fnmap, ctx));
    } else if ((al_eq(hd, sym("bind")) || al_eq(hd, sym("mv-let")))) {
      const rawVars = head(args);
      const prod = head(tail(args));
      const body = tail(tail(args));
      return xanLetOk((bv(xanParseBindSpecs(rawVars, (String(hd) + " in " + ctx))))(), (al_truthy(al_at(bv, 2n)) ? cons(
        null,
        ("Safety error in untyped " + ctx + ": typed " + String(hd) + " binders require type annotations on enclosing function")
      ) : ((!(pairp(prod) &&
        al_eq(head(prod), sym("values")) &&
        al_truthy(xanProperListP(prod)) &&
        (xanProperListLen(al_at(bv, 0n)) === xanProperListLen(tail(prod))))) ? cons(
        null,
        ("Safety error in untyped " + ctx + ": " + String(hd) + " requires (values ...) producer with matching arity")
      ) : xanLetOk((pr(xanUntypedSafetyList(tail(prod), bvars, env, tsigs, vmap, sopmap, fnmap, ctx)))(), xanUntypedSafetyList(body, xanModBindSyms(al_at(bv, 0n), bvars), xanDelSyms(al_at(bv, 0n), env), tsigs, vmap, sopmap, fnmap, ctx)))));
    } else if ((al_eq(hd, sym("if")) && ((alen === 2n) || (alen === 3n)))) {
      return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
    } else if (((al_eq(hd, sym("progn")) || al_eq(hd, sym("with-arena"))) && (alen >= 1n))) {
      return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
    } else if ((al_eq(hd, sym("and")) || al_eq(hd, sym("or")))) {
      return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
    } else if ((al_eq(hd, sym("not")) && (alen === 1n))) {
      return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
    } else if (al_eq(hd, sym("cond"))) {
      return xanUntypedSafetyCond(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
    } else if ((al_eq(hd, sym("case")) && (alen >= 2n))) {
      return xanLetOk((ccr(xanCaseValidateClauses(tail(args), null, null)))(sr(xanUntypedSafetyExpr(head(args), bvars, env, tsigs, vmap, sopmap, fnmap, ctx))), xanUntypedSafetyCase(tail(args), bvars, env, tsigs, vmap, sopmap, fnmap, ctx));
    } else if ((al_eq(hd, sym("match")) && (alen >= 2n))) {
      if ((!(al_truthy(xanUntypedMatchHasCatchallP(tail(args), vmap))))) {
        return cons(
          null,
          ("Safety error in untyped " + ctx + ": match requires an unconditional wildcard/variable catch-all clause")
        );
      } else {
        return xanLetOk((sr(xanUntypedSafetyExpr(head(args), bvars, env, tsigs, vmap, sopmap, fnmap, ctx)))(), xanUntypedSafetyMatch(tail(args), bvars, env, tsigs, vmap, sopmap, fnmap, ctx));
      }
    } else if (tsigs.has(hd)) {
      const sig = tsigs.get(hd);
      if (((al_at(sig, 0n) === null) &&
        (al_at(sig, 3n) === null) &&
        (al_at(sig, 8n) === null) &&
        (alen === 0n))) {
        return cons(true, null);
      } else {
        return cons(
          null,
          ("Safety error in untyped " + ctx + ": cannot call typed/contracted function '" + String(hd) + "' from untyped function (add type annotations to caller)")
        );
      }
    } else if (((al_eq(hd, sym("null")) ||
        al_eq(hd, sym("pairp")) ||
        al_eq(hd, sym("numberp")) ||
        al_eq(hd, sym("stringp")) ||
        al_eq(hd, sym("symbolp")) ||
        al_eq(hd, sym("vecp")) ||
        al_eq(hd, sym("pvecp")) ||
        al_eq(hd, sym("mapp")) ||
        al_eq(hd, sym("pidp")) ||
        al_eq(hd, sym("f64p")) ||
        al_eq(hd, sym("slicep")) ||
        al_eq(hd, sym("functionp")) ||
        al_eq(hd, sym("i64-vecp")) ||
        al_eq(hd, sym("f64-vecp")) ||
        al_eq(hd, sym("f32-vecp")) ||
        al_eq(hd, sym("i32-vecp")) ||
        al_eq(hd, sym("u8-vecp")) ||
        al_eq(hd, sym("str"))) &&
      (alen === 1n))) {
      return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
    } else if (((al_eq(hd, sym("equal")) || al_eq(hd, sym("cons"))) && (alen === 2n))) {
      return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
    } else if ((al_eq(hd, sym("list")) || al_eq(hd, sym("vec")))) {
      return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
    } else if ((al_eq(hd, sym("map")) && (al_mod(alen, 2n) === 0n))) {
      return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
    } else if (((al_eq(hd, sym("make-map")) || al_eq(hd, sym("pvec-empty"))) && (alen === 0n))) {
      return cons(true, null);
    } else if ((al_eq(hd, sym("f64")) && (alen === 1n) && numberp(head(args)))) {
      return cons(true, null);
    } else if ((al_eq(hd, sym("fx+")) ||
      al_eq(hd, sym("fx-")) ||
      al_eq(hd, sym("fx*")) ||
      al_eq(hd, sym("fx/")) ||
      al_eq(hd, sym("fxmod")) ||
      al_eq(hd, sym("fx<")) ||
      al_eq(hd, sym("fx<=")) ||
      al_eq(hd, sym("fx>")) ||
      al_eq(hd, sym("fx>=")) ||
      al_eq(hd, sym("fx=")) ||
      al_eq(hd, sym("fxand")) ||
      al_eq(hd, sym("fxor")) ||
      al_eq(hd, sym("fxxor")) ||
      al_eq(hd, sym("fxshl")) ||
      al_eq(hd, sym("fxshr")))) {
      if (al_truthy(xanUntypedFxConstOkP(hd, args))) {
        return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
      } else {
        return cons(
          null,
          ("Safety error in untyped " + ctx + ": unprovable fixnum bounds/overflow in (" + String(hd) + " ...)")
        );
      }
    } else if ((al_eq(hd, sym("+")) ||
      al_eq(hd, sym("-")) ||
      al_eq(hd, sym("*")) ||
      al_eq(hd, sym("/")) ||
      al_eq(hd, sym("mod")))) {
      if (al_truthy(xanUntypedIntConstExprP(expr))) {
        return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
      } else {
        return cons(
          null,
          ("Safety error in untyped " + ctx + ": unprovable integer operands/divisor in (" + String(hd) + " ...)")
        );
      }
    } else if ((al_eq(hd, sym("<")) ||
      al_eq(hd, sym("<=")) ||
      al_eq(hd, sym(">")) ||
      al_eq(hd, sym(">=")) ||
      al_eq(hd, sym("=")))) {
      if (((alen === 2n) && al_truthy(xanUntypedIntConstListP(args)))) {
        return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
      } else {
        return cons(
          null,
          ("Safety error in untyped " + ctx + ": unprovable integer comparison in (" + String(hd) + " ...)")
        );
      }
    } else if ((al_eq(hd, sym("eq")) && (alen === 2n))) {
      const a = nth(0n, args);
      const b = nth(1n, args);
      if (((pairp(a) && al_eq(head(a), sym("quote")) && symbolp(head(tail(a)))) ||
        (pairp(b) && al_eq(head(b), sym("quote")) && symbolp(head(tail(b)))) ||
        (a === null) ||
        (b === null) ||
        al_eq(a, true) ||
        al_eq(b, true) ||
        al_truthy(xanUntypedIsFxLit(a)) ||
        al_truthy(xanUntypedIsFxLit(b)))) {
        return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
      } else {
        return cons(null, ("Safety error in untyped " + ctx + ": eq on potentially heap/bigint values"));
      }
    } else if ((al_eq(hd, sym("i64-vec-make")) ||
      al_eq(hd, sym("i32-vec-make")) ||
      al_eq(hd, sym("u8-vec-make")) ||
      al_eq(hd, sym("f32-vec-make")) ||
      al_eq(hd, sym("f64-vec-make")))) {
      const vt = (() => {
        switch (hd) {
          case sym("i64-vec-make"):
          {
            return sym("i64vec");
          }
          case sym("i32-vec-make"):
          {
            return sym("i32vec");
          }
          case sym("u8-vec-make"):
          {
            return sym("u8vec");
          }
          case sym("f32-vec-make"):
          {
            return sym("f32vec");
          }
          default:
          {
            return sym("f64vec");
          }
        }
      })();
      if (((alen === 2n) &&
        numberp(nth(0n, args)) &&
        (nth(0n, args) >= 0n) &&
        (nth(0n, args) <= xanVcVecCapFor(vt)) &&
        al_truthy(xanUntypedElemConstOkP(vt, nth(1n, args))))) {
        return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
      } else {
        return cons(null, ("Safety error in untyped " + ctx + ": unprovable cap/element domain in " + String(hd)));
      }
    } else if ((al_eq(hd, sym("i64-vec-from-list")) ||
      al_eq(hd, sym("i32-vec-from-list")) ||
      al_eq(hd, sym("u8-vec-from-list")) ||
      al_eq(hd, sym("f32-vec-from-list")) ||
      al_eq(hd, sym("f64-vec-from-list")))) {
      if ((!(xanUntypedConstVecInfo(expr, env) === null))) {
        return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
      } else {
        return cons(null, ("Safety error in untyped " + ctx + ": unprovable literal list/domain in " + String(hd)));
      }
    } else if ((al_eq(hd, sym("i64-vec-len")) ||
      al_eq(hd, sym("i32-vec-len")) ||
      al_eq(hd, sym("u8-vec-len")) ||
      al_eq(hd, sym("f32-vec-len")) ||
      al_eq(hd, sym("f64-vec-len")) ||
      al_eq(hd, sym("i64-vec-sum")) ||
      al_eq(hd, sym("i32-vec-sum")) ||
      al_eq(hd, sym("u8-vec-sum")) ||
      al_eq(hd, sym("f32-vec-sum")) ||
      al_eq(hd, sym("f64-vec-sum")))) {
      const want = (() => {
        switch (hd) {
          case sym("i64-vec-len"):
          case sym("i64-vec-sum"):
          {
            return sym("i64vec");
          }
          case sym("i32-vec-len"):
          case sym("i32-vec-sum"):
          {
            return sym("i32vec");
          }
          case sym("u8-vec-len"):
          case sym("u8-vec-sum"):
          {
            return sym("u8vec");
          }
          case sym("f32-vec-len"):
          case sym("f32-vec-sum"):
          {
            return sym("f32vec");
          }
          default:
          {
            return sym("f64vec");
          }
        }
      })();
      const vi = ((alen === 1n) ? xanUntypedConstVecInfo(nth(0n, args), env) : null);
      if (((!(vi === null)) && al_eq(head(vi), want))) {
        return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
      } else {
        return cons(null, ("Safety error in untyped " + ctx + ": unprovable vector type in " + String(hd)));
      }
    } else if ((al_eq(hd, sym("i64-vec-ref")) ||
      al_eq(hd, sym("i32-vec-ref")) ||
      al_eq(hd, sym("u8-vec-ref")) ||
      al_eq(hd, sym("f32-vec-ref")) ||
      al_eq(hd, sym("f64-vec-ref")))) {
      const want = (() => {
        switch (hd) {
          case sym("i64-vec-ref"):
          {
            return sym("i64vec");
          }
          case sym("i32-vec-ref"):
          {
            return sym("i32vec");
          }
          case sym("u8-vec-ref"):
          {
            return sym("u8vec");
          }
          case sym("f32-vec-ref"):
          {
            return sym("f32vec");
          }
          default:
          {
            return sym("f64vec");
          }
        }
      })();
      const vi = ((alen === 2n) ? xanUntypedConstVecInfo(nth(0n, args), env) : null);
      const idx = ((alen === 2n) ? nth(1n, args) : null);
      if (((!(vi === null)) && al_eq(head(vi), want) && numberp(idx) && (idx >= 0n) && (idx < tail(vi)))) {
        return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
      } else {
        return cons(null, ("Safety error in untyped " + ctx + ": unprovable kind/bounds in " + String(hd)));
      }
    } else if ((al_eq(hd, sym("i64-vec-set")) ||
      al_eq(hd, sym("i32-vec-set")) ||
      al_eq(hd, sym("u8-vec-set")) ||
      al_eq(hd, sym("f32-vec-set")) ||
      al_eq(hd, sym("f64-vec-set")))) {
      const want = (() => {
        switch (hd) {
          case sym("i64-vec-set"):
          {
            return sym("i64vec");
          }
          case sym("i32-vec-set"):
          {
            return sym("i32vec");
          }
          case sym("u8-vec-set"):
          {
            return sym("u8vec");
          }
          case sym("f32-vec-set"):
          {
            return sym("f32vec");
          }
          default:
          {
            return sym("f64vec");
          }
        }
      })();
      const vi = ((alen === 3n) ? xanUntypedConstVecInfo(nth(0n, args), env) : null);
      const idx = ((alen === 3n) ? nth(1n, args) : null);
      const val = ((alen === 3n) ? nth(2n, args) : null);
      if (((!(vi === null)) &&
        al_eq(head(vi), want) &&
        numberp(idx) &&
        (idx >= 0n) &&
        (idx < tail(vi)) &&
        al_truthy(xanUntypedElemConstOkP(want, val)))) {
        return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
      } else {
        return cons(null, ("Safety error in untyped " + ctx + ": unprovable kind/bounds/domain in " + String(hd)));
      }
    } else if ((al_eq(hd, sym("i32-vec-add")) ||
      al_eq(hd, sym("f32-vec-add")) ||
      al_eq(hd, sym("f64-vec-add")) ||
      al_eq(hd, sym("i32-vec-dot")) ||
      al_eq(hd, sym("f32-vec-dot")) ||
      al_eq(hd, sym("f64-vec-dot")))) {
      const want = (() => {
        switch (hd) {
          case sym("i32-vec-add"):
          case sym("i32-vec-dot"):
          {
            return sym("i32vec");
          }
          case sym("f32-vec-add"):
          case sym("f32-vec-dot"):
          {
            return sym("f32vec");
          }
          default:
          {
            return sym("f64vec");
          }
        }
      })();
      const v1 = ((alen === 2n) ? xanUntypedConstVecInfo(nth(0n, args), env) : null);
      const v2 = ((alen === 2n) ? xanUntypedConstVecInfo(nth(1n, args), env) : null);
      if (((!(v1 === null)) &&
        (!(v2 === null)) &&
        al_eq(head(v1), want) &&
        al_eq(head(v2), want) &&
        (tail(v1) === tail(v2)))) {
        return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
      } else {
        return cons(null, ("Safety error in untyped " + ctx + ": unprovable kind/equal lengths in " + String(hd)));
      }
    } else if ((al_eq(hd, sym("f32-vec-scale")) || al_eq(hd, sym("f64-vec-scale")))) {
      const want = (al_eq(hd, sym("f32-vec-scale")) ? sym("f32vec") : sym("f64vec"));
      const vi = ((alen === 2n) ? xanUntypedConstVecInfo(nth(0n, args), env) : null);
      const k = ((alen === 2n) ? nth(1n, args) : null);
      if (((!(vi === null)) && al_eq(head(vi), want) && al_truthy(xanUntypedF64LitP(k)))) {
        return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
      } else {
        return cons(null, ("Safety error in untyped " + ctx + ": unprovable kind/float scalar in " + String(hd)));
      }
    } else if (al_eq(hd, sym("u8-vec-find"))) {
      const vi = ((alen === 3n) ? xanUntypedConstVecInfo(nth(0n, args), env) : null);
      const b = ((alen === 3n) ? nth(1n, args) : null);
      const s = ((alen === 3n) ? nth(2n, args) : null);
      if (((!(vi === null)) &&
        al_eq(head(vi), sym("u8vec")) &&
        numberp(b) &&
        (b >= 0n) &&
        (b <= 255n) &&
        numberp(s) &&
        (s >= 0n) &&
        (s <= tail(vi)))) {
        return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
      } else {
        return cons(null, ("Safety error in untyped " + ctx + ": unprovable kind/bounds in u8-vec-find"));
      }
    } else if (al_truthy(xanIsTypedVecOpP(hd))) {
      return cons(null, ("Safety error in untyped " + ctx + ": unverified typed vector op " + String(hd)));
    } else if ((fnmap.has(hd) && (!tsigs.has(hd)) && (!sopmap.has(hd)) && (!vmap.has(hd)))) {
      const fd = fnmap.get(hd);
      const wantN = xanProperListLen(al_at(fd, 1n));
      if (al_truthy(al_at(fd, 12n))) {
        return cons(
          null,
          ("Safety error in untyped " + ctx + ": cannot call variadic &rest function " + String(hd))
        );
      } else if ((!(alen === wantN))) {
        return cons(null, ("Safety error in untyped " + ctx + ": arity mismatch calling " + String(hd)));
      } else {
        return xanUntypedSafetyList(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx);
      }
    } else {
      return cons(
        null,
        ("Safety error in untyped " + ctx + ": unverified or potentially trapping op (" + String(hd) + " ...) requires type annotations")
      );
    }
  }
}

/** Audit all cond clauses under the untyped safety whitelist. */
function xanUntypedSafetyCond(cls, bvars, env, tsigs, vmap, sopmap, fnmap, ctx) {
  if ((cls === null)) {
    return cons(true, null);
  } else {
    return xanLetOk((r(xanUntypedSafetyList(head(cls), bvars, env, tsigs, vmap, sopmap, fnmap, ctx)))(), xanUntypedSafetyCond(tail(cls), bvars, env, tsigs, vmap, sopmap, fnmap, ctx));
  }
}

/** Audit all case branch bodies under the untyped safety whitelist. */
function xanUntypedSafetyCase(cls, bvars, env, tsigs, vmap, sopmap, fnmap, ctx) {
  if ((cls === null)) {
    return cons(true, null);
  } else {
    return xanLetOk((r(xanUntypedSafetyList(tail(head(cls)), bvars, env, tsigs, vmap, sopmap, fnmap, ctx)))(), xanUntypedSafetyCase(tail(cls), bvars, env, tsigs, vmap, sopmap, fnmap, ctx));
  }
}

/** Audit match :when guards and bodies under the untyped safety whitelist while tracking shadowed pattern variables. */
function xanUntypedSafetyMatch(cls, bvars, env, tsigs, vmap, sopmap, fnmap, ctx) {
  if ((cls === null)) {
    return cons(true, null);
  } else {
    const sr = xanSplitMatchClause(head(cls));
    const pvars = xanPatVarList(al_at(sr, 1n), vmap, null);
    const bv1 = xanModBindSyms(pvars, bvars);
    const env1 = xanDelSyms(pvars, env);
    return xanLetOk((gr(
      (
        al_truthy(al_at(sr, 2n))
          ? xanUntypedSafetyExpr(al_at(sr, 3n), bv1, env1, tsigs, vmap, sopmap, fnmap, ctx)
          : cons(true, null)
      )
    ))(br(xanUntypedSafetyList(al_at(sr, 4n), bv1, env1, tsigs, vmap, sopmap, fnmap, ctx))), xanUntypedSafetyMatch(tail(cls), bvars, env, tsigs, vmap, sopmap, fnmap, ctx));
  }
}

/** Verify a law / bidi-law / verify-theorem */
function xanVcVerifyLaw(lawForm, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, normAmap) {
  const lnm = nth(1n, lawForm);
  const lvars = nth(2n, lawForm);
  const lhs = nth(3n, lawForm);
  const rhs = nth(4n, lawForm);
  if (al_truthy(xanKCheckPolyLaw(lvars, lhs, rhs))) {
    return cons(true, cons(1n, 1n));
  } else {
    const pkinds = xanRepeatKind(xanProperListLen(lvars), sym("int"), null);
    const st0 = xanStInit();
    const pv = xanVcAllocParams(lvars, pkinds, 0n, st0, new Map(), null, null, null);
    const st1 = al_at(pv, 0n);
    const env0 = al_at(pv, 1n);
    const tctx = [tmap, normAmap, null, new Map(), new Map()];
    const g0 = [smap, dmap, vmap, fnmap, tsigs, cg, null, al_at(pv, 2n), null, null, 0n, sopmap, tctx];
    return xanLetOk((sf(xanVcProvePred([sym("equal"), lhs, rhs], env0, xanStEvOff(st1), g0, ("law " + String(lnm)))))(), cons(true, cons(al_at(sf, 6n), al_at(sf, 7n))));
  }
}

/** Build a list repeating a single semantic kind n times (for universally quantified law variables). */
function xanRepeatKind(n, k, acc) {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xanRepeatKind(al_wrap((n - 1n)), k, cons(k, acc));
  }
}

/** Return true if any element in a parameter-type list carries an explicit type annotation. */
function xanHasAnyNonnullP(xs) {
  if ((xs === null)) {
    return null;
  } else if ((!(head(xs) === null))) {
    return true;
  } else {
    return xanHasAnyNonnullP(tail(xs));
  }
}

/** Bind a function's explicit type parameters to distinct opaque (tparam . sym) kinds for parametric verification. */
function xanBindFnTparams(tps, m) {
  if ((tps === null)) {
    return m;
  } else {
    return xanBindFnTparams(tail(tps), mapPut(m, head(tps), cons(sym("tparam"), head(tps))));
  }
}

/** Resolve every parameter type annotation in a typed signature under a type-parameter binding map. */
function xanTypedParamKindsIn(ptypes, smap, dmap, tpBind, acc) {
  if ((ptypes === null)) {
    return cons(true, reverse(acc));
  } else {
    const k = xanTypeKind(head(ptypes), smap, dmap, tpBind);
    if ((k === null)) {
      return cons(null, null);
    } else {
      return xanTypedParamKindsIn(tail(ptypes), smap, dmap, tpBind, cons(k, acc));
    }
  }
}

/**
 * Build typed signatures table for all fully-typed pure defuns (reject partially-typed signatures and pure future types!)
 * Build a typed signature vector for a defun; when allow-eff-p is true, also builds signatures for typed !e functions.
 */
function xanTryBuildTsigCore(d, smap, dmap, recursion, allowEffP) {
  const nm = al_at(d, 0n);
  const pnames = al_at(d, 1n);
  const ptypes = al_at(d, 2n);
  const retTy = al_at(d, 3n);
  const capMode = al_at(d, 4n);
  const reqs = al_at(d, 6n);
  const ens = al_at(d, 7n);
  const decs = al_at(d, 8n);
  const fnTps = al_at(d, 10n);
  const fnEps = al_at(d, 11n);
  const hasC = (al_bool((!(reqs === null))) || (al_bool((!(ens === null))) || al_bool((!(decs === null)))));
  const hasT = (
    (!(retTy === null))
      ? true
      : al_or(
        xanHasAnyNonnullP(ptypes),
        () => (al_bool((!(fnTps === null))) || al_bool((!(fnEps === null))))
      )
  );
  if ((((!al_truthy(allowEffP)) && al_eq(capMode, sym("effect"))) ||
    (!(al_truthy(hasC) || al_truthy(hasT))))) {
    return cons(true, null);
  } else if (al_truthy(al_at(d, 12n))) {
    return cons(
      null,
      ("Verification error in " + String(nm) + ": variadic &rest function is not modeled in pure verification (fails closed)")
    );
  } else if ((((!(retTy === null)) && al_truthy(xanTypeMentionsFutureP(retTy, smap, dmap, new Map()))) ||
    al_truthy(xanTypeListMentionsFutureP(ptypes, smap, dmap, new Map())))) {
    return cons(
      null,
      ("Verification error in " + String(nm) + ": future / (future T) is impure concurrency and fails closed in pure verification")
    );
  } else {
    const tpBind = ((fnTps === null) ? null : xanBindFnTparams(fnTps, new Map()));
    const retK = ((retTy === null) ? null : xanTypeKind(retTy, smap, dmap, tpBind));
    const pkr = xanTypedParamKindsIn(ptypes, smap, dmap, tpBind, null);
    if (((retK === null) || (head(pkr) === null))) {
      return cons(
        null,
        ("Verification error in " + String(nm) + ": cannot verify contract or partially-typed/unmodeled signature")
      );
    } else {
      const kind = recursion.get(nm);
      return cons(
        true,
        [
          pnames,
          tail(pkr),
          retK,
          reqs,
          ens,
          decs,
          (al_eq(kind, sym("self")) || al_eq(kind, sym("mutual"))),
          al_eq(kind, sym("mutual")),
          fnTps,
          ptypes,
          retTy
        ]
      );
    }
  }
}

/** Build a typed signature vector for a pure defun, skipping effectful and untyped functions. */
function xanTryBuildTsig(d, smap, dmap, recursion) {
  return xanTryBuildTsigCore(d, smap, dmap, recursion, null);
}

/** Build the verified typed-signature table for all fully-typed pure defuns, rejecting partially-typed signatures. */
function xanBuildTsigs(defuns, smap, dmap, recursion, tsigs) {
  if ((defuns === null)) {
    return cons(true, tsigs);
  } else {
    const d = head(defuns);
    return xanLetOk((r(xanTryBuildTsig(d, smap, dmap, recursion)))(), (() => {
      const tsigs1 = ((r === null) ? tsigs : mapPut(tsigs, al_at(d, 0n), r));
      return xanBuildTsigs(tail(defuns), smap, dmap, recursion, tsigs1);
    })());
  }
}

/** Audit all pure defuns for purity, caps, hygiene, typed bind/lambda, and match exhaustiveness (and validate typed bind/lambda in effectful bodies). */
function xanAuditAllDefuns(defuns, allowed, effects, dmap, smap, vmap, tmap, normAmap) {
  if ((defuns === null)) {
    return cons(true, null);
  } else {
    const d = head(defuns);
    const nm = al_at(d, 0n);
    const capMode = al_at(d, 4n);
    const name = String(nm);
    const tctx = [tmap, normAmap, xanModBindSyms(al_at(d, 10n), new Map()), xanModBindSyms(al_at(d, 11n), new Map())];
    if (al_eq(capMode, sym("effect"))) {
      return xanLetOk((_er(xanAuditEffExprList(al_at(d, 9n), xanModBindSyms(al_at(d, 1n), new Map()), tctx, name)))(), xanAuditAllDefuns(tail(defuns), allowed, effects, dmap, smap, vmap, tmap, normAmap));
    } else if (al_truthy(al_at(d, 12n))) {
      return cons(
        null,
        ("Verification error in " + name + ": variadic &rest function is not modeled in pure verification (fails closed)")
      );
    } else {
      const bnd = xanModBindSyms(al_at(d, 1n), new Map());
      const reqs = al_at(d, 6n);
      const ens = al_at(d, 7n);
      const decs = al_at(d, 8n);
      const empty = cons(true, null);
      return xanLetOk((r1(
        (
          (reqs === null)
            ? empty
            : xanAuditExprList(reqs, bnd, ("requires of " + name), allowed, effects, dmap, smap, vmap, tctx)
        )
      ))(
        r2(
          (
            (ens === null)
              ? empty
              : xanAuditExprList(ens, mapPut(bnd, sym("result"), true), ("ensures of " + name), allowed, effects, dmap, smap, vmap, tctx)
          )
        ),
        r3(
          (
            (decs === null)
              ? empty
              : xanAuditExprList(decs, bnd, ("decreases of " + name), allowed, effects, dmap, smap, vmap, tctx)
          )
        ),
        r4(xanAuditExprList(al_at(d, 9n), bnd, name, allowed, effects, dmap, smap, vmap, tctx))
      ), xanAuditAllDefuns(tail(defuns), allowed, effects, dmap, smap, vmap, tmap, normAmap));
    }
  }
}

/** Audit all top-level law/bidi-law/verify-theorem forms for duplicate names, purity, and hygiene. */
function xanAuditAllLaws(laws, allowed, effects, dmap, smap, vmap, seen, tmap, normAmap) {
  if ((laws === null)) {
    return cons(true, null);
  } else {
    const f = head(laws);
    const name = nth(1n, f);
    const lnm = String(name);
    const bnd = xanModBindSyms(nth(2n, f), new Map());
    const tctx = [tmap, normAmap, new Map(), new Map()];
    if (seen.has(name)) {
      return cons(null, ("Duplicate law name '" + lnm + "'"));
    } else {
      return xanLetOk((r1(xanAuditExpr(nth(3n, f), bnd, ("law " + lnm), allowed, effects, dmap, smap, vmap, tctx)))(r2(xanAuditExpr(nth(4n, f), bnd, ("law " + lnm), allowed, effects, dmap, smap, vmap, tctx))), xanAuditAllLaws(tail(laws), allowed, effects, dmap, smap, vmap, mapPut(seen, name, true), tmap, normAmap));
    }
  }
}

/** Verify every pure defun (full certifying VC verification for typed defuns; fail-closed whitelist for untyped). */
function xanVerifyAllDefuns(defuns, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, recursion, tmap, normAmap, specs, vcs, certs) {
  if ((defuns === null)) {
    return cons(true, [specs, vcs, certs]);
  } else {
    const d = head(defuns);
    const nm = al_at(d, 0n);
    const capMode = al_at(d, 4n);
    if (al_eq(capMode, sym("effect"))) {
      return xanVerifyAllDefuns(tail(defuns), smap, dmap, vmap, fnmap, tsigs, cg, sopmap, recursion, tmap, normAmap, specs, vcs, certs);
    } else if (tsigs.has(nm)) {
      return xanLetOk((res(xanVcVerifyTypedDefun(d, tsigs.get(nm), smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, normAmap)))(), xanVerifyAllDefuns(tail(defuns), smap, dmap, vmap, fnmap, tsigs, cg, sopmap, recursion, tmap, normAmap, (al_truthy(al_at(res, 0n)) ? al_wrap((specs + 1n)) : specs), al_wrap((vcs + al_at(res, 1n))), al_wrap((certs + al_at(res, 2n)))));
    } else {
      const known = recursion.get(nm);
      const outgoing = ((known === null) ? cg.get(nm) : null);
      const directSelf = member(nm, outgoing);
      const next = (
        ((outgoing === null) || al_truthy(directSelf))
          ? recursion
          : xanCgScanRoot(nm, outgoing, cg, recursion)
      );
      const kind = ((known === null) ? next.get(nm) : known);
      if ((al_truthy(directSelf) || al_eq(kind, sym("self")) || al_eq(kind, sym("mutual")))) {
        return cons(
          null,
          ("Verification error in " + String(nm) + ": recursive untyped pure function is not supported (add type annotations and decreases/ADT measure)")
        );
      } else {
        const bvars = xanModBindSyms(al_at(d, 1n), new Map());
        return xanLetOk((sr(xanUntypedSafetyList(al_at(d, 9n), bvars, new Map(), tsigs, vmap, sopmap, fnmap, String(nm))))(), xanVerifyAllDefuns(tail(defuns), smap, dmap, vmap, fnmap, tsigs, cg, sopmap, next, tmap, normAmap, specs, vcs, certs));
      }
    }
  }
}

/** Verify every law, bidi-law, and verify-theorem via kernel polynomial equality or certifying LIA/CC VCs. */
function xanVerifyAllLaws(laws, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, normAmap, lcnt, vcs, certs) {
  if ((laws === null)) {
    return cons(true, [lcnt, vcs, certs]);
  } else {
    return xanLetOk((vr(xanVcVerifyLaw(head(laws), smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, normAmap)))(), xanVerifyAllLaws(tail(laws), smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, normAmap, al_wrap((lcnt + 1n)), al_wrap((vcs + head(vr))), al_wrap((certs + tail(vr)))));
  }
}

/**
 * Normalize one struct/defstruct form's parenthesized field list `(struct S ((f T) ...))` (as emitted by the
 * `newtype` macro) into the flat `(struct S (f T) ...)` shape, mirroring the compiler's field-list reader.
 */
function xanNormStructForm(f) {
  if ((pairp(f) &&
    (al_eq(head(f), sym("struct")) || al_eq(head(f), sym("defstruct"))) &&
    pairp(tail(f)) &&
    pairp(tail(tail(f))) &&
    (tail(tail(tail(f))) === null))) {
    const f0 = head(tail(tail(f)));
    if ((pairp(f0) && al_truthy(xanProperListP(f0)) && pairp(head(f0)))) {
      return cons(head(f), cons(head(tail(f)), f0));
    } else {
      return f;
    }
  } else {
    return f;
  }
}

/** Apply xan-norm-struct-form to every top-level form and to every form directly inside a module body. */
function xanNormStructForms(forms, acc) {
  if ((!pairp(forms))) {
    return reverse(acc);
  } else {
    const f = head(forms);
    return xanNormStructForms(tail(forms), cons(
      (
        (pairp(f) && al_eq(head(f), sym("module")) && pairp(tail(f)) && al_truthy(xanProperListP(f)))
          ? cons(sym("module"), cons(head(tail(f)), xanNormStructForms(tail(tail(f)), null)))
          : xanNormStructForm(f)
      ),
      acc
    ));
  }
}

/**
 * Compiler match semantics: a bare top-level `else` clause head is the non-binding catch-all, so it is rewritten to
 * `_` once up front and every later pattern pass treats any remaining `else` as an ordinary binder.
 */
function xanMnormClauses(cls, racc) {
  if ((cls === null)) {
    return cons(true, reverse(racc));
  } else if ((!pairp(cls))) {
    return cons(true, xanRevAppend(racc, cls));
  } else if ((pairp(head(cls)) &&
    symbolp(head(head(cls))) &&
    (!(head(head(cls)) === null)) &&
    al_equal(stringDowncase(String(head(head(cls)))), "else"))) {
    return xanMnormClauses(tail(cls), cons(cons(sym("_"), tail(head(cls))), racc));
  } else {
    return xanMnormClauses(tail(cls), cons(head(cls), racc));
  }
}

/** Normalizes the clause heads of one `match`/`recv-match` form. */
function xanMnormMatchForm(e) {
  if (al_eq(head(e), sym("recv-match"))) {
    return xanLetOk((ncls(xanMnormClauses(tail(e), null)))(), cons(true, cons(head(e), ncls)));
  } else if (pairp(tail(e))) {
    return xanLetOk((ncls(xanMnormClauses(tail(tail(e)), null)))(), cons(true, cons(head(e), cons(head(tail(e)), ncls))));
  } else {
    return cons(true, e);
  }
}

/**
 * Explicit-stack rewriter applying `xan-mnorm-match-form` to every `match`/`recv-match` in an expression tree;
 * quoted data is left untouched. Returns `(t . expr)`.
 */
function xanMnormEval(e, kstk) {
  if (((!pairp(e)) ||
    (!al_truthy(xanProperListP(e))) ||
    al_eq(head(e), sym("quote")) ||
    al_eq(head(e), sym("__xa_vec_lit")) ||
    al_eq(head(e), sym("__xan_float")) ||
    al_eq(head(e), sym("quasiquote")))) {
    return xanMnormCont(cons(true, e), kstk);
  } else {
    const r = (
      (al_eq(head(e), sym("match")) || al_eq(head(e), sym("recv-match")))
        ? xanMnormMatchForm(e)
        : cons(true, e)
    );
    if ((head(r) === null)) {
      return r;
    } else {
      return xanMnormEval(head(tail(r)), cons([null, tail(tail(r))], kstk));
    }
  }
}

/** Continuation step of `xan-mnorm-eval` rebuilding normalized lists bottom-up. */
function xanMnormCont(res, kstk) {
  if ((head(res) === null)) {
    return res;
  } else if ((kstk === null)) {
    return res;
  } else {
    const fr = head(kstk);
    const done = cons(tail(res), al_at(fr, 0n));
    const todo = al_at(fr, 1n);
    if ((todo === null)) {
      return xanMnormCont(cons(true, reverse(done)), tail(kstk));
    } else {
      return xanMnormEval(head(todo), cons([done, tail(todo)], tail(kstk)));
    }
  }
}

/** Most files have no match syntax; skip the rebuilding traversal unless a match head may be present. */
// local
/** @param {readonly unknown[]} pending @returns {boolean} */
function xanMnormNeededP(e, pending) {
  if (pairp(e)) {
    const hd = head(e);
    return (
      al_eq(hd, sym("match"))
        ? true
        : (al_eq(hd, sym("recv-match")) ? true : xanMnormNeededP(hd, cons(tail(e), pending)))
    );
  } else if ((pending === null)) {
    return null;
  } else {
    return xanMnormNeededP(head(pending), tail(pending));
  }
}

/** Prepare & audit parsed AST forms -> (cons t (vec smap dmap vmap defuns fnmap laws tsigs cg sopmap recursion tmap norm-amap allowed effects)) | (cons nil err) */
function xanPrepareForms(rawForms) {
  const structForms = xanNormStructForms(rawForms, null);
  return xanLetOk((nforms(
    (
      al_truthy(xanMnormNeededP(structForms, null))
        ? xanMnormEval(structForms, null)
        : cons(true, structForms)
    )
  ))(
    flat(xanFlattenModules(nforms)),
    forms(xanExpandThreadForms(flat)),
    tav(xanCollectTypeArities(forms, new Map(), new Map(), null, new Map())),
    normAmap(xanValidateAndNormAliases(al_at(tav, 2n), al_at(tav, 0n), al_at(tav, 1n))),
    dv(xanCollectDecls(forms, al_at(tav, 0n), normAmap, new Map(), null, new Map(), new Map(), null, new Map(), null, new Map(), new Map(), new Map()))
  ), (() => {
    const tmap = al_at(tav, 0n);
    const smap = al_at(dv, 0n);
    const snames = al_at(dv, 1n);
    const dmap = al_at(dv, 2n);
    const vmap = al_at(dv, 3n);
    const defuns = al_at(dv, 4n);
    const fnmap = al_at(dv, 5n);
    const laws = al_at(dv, 6n);
    const effects = al_at(dv, 7n);
    const allowed = al_at(dv, 8n);
    return xanLetOk((_a1(xanAuditAllDefuns(defuns, allowed, effects, dmap, smap, vmap, tmap, normAmap)))(_a2(xanAuditAllLaws(laws, allowed, effects, dmap, smap, vmap, new Map(), tmap, normAmap))), (() => {
      const cg = xanBuildCg(defuns, fnmap, new Map());
      const recursion = xanCgScanTyped(defuns, cg, new Map());
      return xanLetOk((tsigs(xanBuildTsigs(defuns, smap, dmap, recursion, new Map())))(), cons(
        true,
        [
          smap,
          dmap,
          vmap,
          defuns,
          fnmap,
          laws,
          tsigs,
          cg,
          xanBuildSopmap(snames, smap, new Map()),
          recursion,
          tmap,
          normAmap,
          allowed,
          effects
        ]
      ));
    })());
  })());
}

/**
 * Master Verification Entrypoint for parsed AST forms
 * Returns (cons t (vec defun-cnt spec-cnt law-cnt vc-cnt cert-cnt)) | (cons nil err-msg)
 */
function xanVerifyForms(rawForms) {
  return xanLetOk(p(xanPrepareForms(rawForms))(), (() => {
    const smap = al_at(p, 0n);
    const dmap = al_at(p, 1n);
    const vmap = al_at(p, 2n);
    const defuns = al_at(p, 3n);
    const fnmap = al_at(p, 4n);
    const laws = al_at(p, 5n);
    const tsigs = al_at(p, 6n);
    const cg = al_at(p, 7n);
    const sopmap = al_at(p, 8n);
    const tmap = al_at(p, 10n);
    const normAmap = al_at(p, 11n);
    return xanLetOk((vd(xanVerifyAllDefuns(defuns, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, al_at(p, 9n), tmap, normAmap, 0n, 0n, 0n)))(vl(xanVerifyAllLaws(laws, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, normAmap, 0n, 0n, 0n))), cons(
      true,
      [
        xanProperListLen(defuns),
        al_at(vd, 0n),
        al_at(vl, 0n),
        al_wrap((al_at(vd, 1n) + al_at(vl, 1n))),
        al_wrap((al_at(vd, 2n) + al_at(vl, 2n)))
      ]
    ));
  })());
}

/** Parse an Alien source string with pure try-parse-lisp (failing closed on floats) and run full verification. */
/** @param {string} src @returns {XanResPair} */
function xanVerifySource(src) {
  return xanLetOk(forms(xanParseLisp(src))(), xanVerifyForms(forms));
}

/**
 * Kernel-Certified Optimizer Equivalence Verification (--equiv-orig <orig.aln> --file <opt.aln>)
 * Recursively normalize a list of subexpressions from fx ops to exact integer ring ops for equiv polynomial checking.
 */
function xanStripFxPolyList(xs, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xanStripFxPolyList(tail(xs), cons(xanStripFxPoly(head(xs)), acc));
  }
}

/** Strip verified-safe fx+/fx-/fx* /fxshl into exact ring ops (+, -, *) for kernel polynomial equivalence fallback. */
function xanStripFxPoly(expr) {
  if ((numberp(expr) || symbolp(expr))) {
    return expr;
  } else if ((pairp(expr) && al_truthy(xanProperListP(expr)) && symbolp(head(expr)))) {
    const hd = head(expr);
    const args = tail(expr);
    if ((al_eq(hd, sym("+")) || al_eq(hd, sym("fx+")))) {
      return cons(sym("+"), xanStripFxPolyList(args, null));
    } else if ((al_eq(hd, sym("-")) || al_eq(hd, sym("fx-")))) {
      return cons(sym("-"), xanStripFxPolyList(args, null));
    } else if ((al_eq(hd, sym("*")) || al_eq(hd, sym("fx*")))) {
      return cons(sym("*"), xanStripFxPolyList(args, null));
    } else if ((al_eq(hd, sym("fxshl")) &&
      (xanProperListLen(args) === 2n) &&
      numberp(nth(1n, args)) &&
      (nth(1n, args) >= 0n) &&
      (nth(1n, args) <= 60n))) {
      return [sym("*"), xanStripFxPoly(nth(0n, args)), xanPow2Loop(nth(1n, args), 1n)];
    } else {
      return expr;
    }
  } else {
    return expr;
  }
}

/** Bind pnames2 into env2 using the exact symbolic (vid . kind) entries allocated for pnames1 in env1. */
function xanVcBindAlphaParams(pnames1, pnames2, env1, env2) {
  if (((pnames1 === null) || (pnames2 === null))) {
    return env2;
  } else {
    return xanVcBindAlphaParams(tail(pnames1), tail(pnames2), env1, mapPut(env2, head(pnames2), env1.get(head(pnames1))));
  }
}

/** Prove pointwise value equality across matching element/slot lists of (values ...) or (tuple ...) terms. */
function xanVcProveValEqList(st, ids1, ks1, ids2, ks2, gEq, smap, dmap, nm, lamDepth) {
  if (((ids1 === null) && (ids2 === null))) {
    return cons(true, st);
  } else if (((ids1 === null) || (ids2 === null) || (ks1 === null) || (ks2 === null))) {
    return cons(null, ("Equivalence failed in " + String(nm) + ": compound value arity mismatch"));
  } else {
    return xanLetOk((s1(xanVcProveValEq(st, head(ids1), head(ks1), head(ids2), head(ks2), gEq, smap, dmap, nm, null, lamDepth)))(), xanVcProveValEqList(s1, tail(ids1), tail(ks1), tail(ids2), tail(ks2), gEq, smap, dmap, nm, lamDepth));
  }
}

/** Prove certified semantic equality between two symbolic values (ints via LIA/poly, values/tuples componentwise, pure lambdas extensionally, decidable kinds via CC). */
function xanVcProveValEq(st, id1, k1, id2, k2, gEq, smap, dmap, nm, polyOk, lamDepth) {
  const sk1 = xanUnwrapSingleVal(xanStripUtd(k1));
  const sk2 = xanUnwrapSingleVal(xanStripUtd(k2));
  if ((al_eq(sk1, sym("int")) && al_eq(sk2, sym("int")))) {
    const eqr = xanVcProveIntEq(st, id1, id2, ("opt equivalence in " + String(nm)));
    if (al_truthy(head(eqr))) {
      return eqr;
    } else if (al_truthy(polyOk)) {
      return cons(true, xanStBumpVc(st, 1n, 1n));
    } else {
      return eqr;
    }
  } else if ((id1 === id2)) {
    return cons(true, xanStBumpVc(st, 1n, 1n));
  } else if (((al_truthy(xanValuesKindP(sk1)) && al_truthy(xanValuesKindP(sk2))) ||
    (al_truthy(xanTupleKindP(sk1)) && al_truthy(xanTupleKindP(sk2))))) {
    const tag = (al_truthy(xanValuesKindP(sk1)) ? sym("values") : sym("tuple"));
    const d1 = (al_at(st, 1n)).get(id1);
    const d2 = (al_at(st, 1n)).get(id2);
    if ((al_eq(al_at(d1, 0n), sym("app")) &&
      al_eq(al_at(d1, 1n), tag) &&
      al_eq(al_at(d2, 0n), sym("app")) &&
      al_eq(al_at(d2, 1n), tag) &&
      (xanProperListLen(al_at(d1, 2n)) === xanProperListLen(al_at(d2, 2n))))) {
      return xanVcProveValEqList(st, al_at(d1, 2n), tail(sk1), al_at(d2, 2n), tail(sk2), gEq, smap, dmap, nm, lamDepth);
    } else if (al_truthy(xanKindDecidableEqP(sk1, smap, dmap, new Map()))) {
      const dr = xanStCheckDead(xanStAddTne(st, id1, id2));
      if (al_eq(head(dr), sym("dead"))) {
        return cons(true, xanStBumpVc(st, 1n, 1n));
      } else if (al_eq(head(dr), sym("kernel-err"))) {
        return cons(null, tail(dr));
      } else {
        return cons(
          null,
          ("Equivalence failed in " + String(nm) + ": could not prove optimized value equals original")
        );
      }
    } else {
      return cons(null, ("Equivalence failed in " + String(nm) + ": unmodeled float/opaque equivalence"));
    }
  } else if ((pairp(sk1) &&
    al_eq(head(sk1), sym("fn")) &&
    pairp(sk2) &&
    al_eq(head(sk2), sym("fn")) &&
    (lamDepth < 4n))) {
    const d1 = (al_at(st, 1n)).get(id1);
    const d2 = (al_at(st, 1n)).get(id2);
    if ((!(al_eq(al_at(d1, 0n), sym("var")) &&
      (al_len(d1) >= 4n) &&
      al_eq(al_at(d2, 0n), sym("var")) &&
      (al_len(d2) >= 4n)))) {
      return cons(null, ("Equivalence failed in " + String(nm) + ": unmodeled opaque function equivalence"));
    } else {
      const l1 = al_at(d1, 3n);
      const l2 = al_at(d2, 3n);
      const pnames1 = al_at(l1, 0n);
      const pkinds1 = al_at(l1, 1n);
      const pguards1 = al_at(l1, 2n);
      const hasRet1 = al_at(l1, 3n);
      const finalRk1 = al_at(l1, 4n);
      const body1 = al_at(l1, 5n);
      const env1 = al_at(l1, 6n);
      const pnames2 = al_at(l2, 0n);
      const pkinds2 = al_at(l2, 1n);
      const pguards2 = al_at(l2, 2n);
      const hasRet2 = al_at(l2, 3n);
      const finalRk2 = al_at(l2, 4n);
      const body2 = al_at(l2, 5n);
      const env2 = al_at(l2, 6n);
      if ((!((xanProperListLen(pnames1) === xanProperListLen(pnames2)) &&
        al_equal(pkinds1, pkinds2) &&
        al_equal(pguards1, pguards2) &&
        al_eq(hasRet1, hasRet2) &&
        al_equal(finalRk1, finalRk2)))) {
        return cons(null, ("Equivalence failed in " + String(nm) + ": lambda signature or guard mismatch"));
      } else {
        const stIn = xanStWithEvs(xanStWithCounts(st, 0n, 0n), xanStEvs(st), null);
        const pv = xanVcAllocParamsG(pnames1, pkinds1, pguards1, 0n, stIn, env1, null, null, true);
        const stL = al_at(pv, 0n);
        const lamEnv1 = al_at(pv, 1n);
        const lamEnv2 = xanVcBindAlphaParams(pnames1, pnames2, lamEnv1, env2);
        const gLam = xanGeForLambda(gEq);
        const lnm = ("lambda in " + String(nm));
        return xanLetOk((brs1(xanVcEvalProgn(body1, lamEnv1, stL, gLam, finalRk1)))(
          er(xanVcCheckEquivBrs1(brs1, body2, lamEnv2, gLam, finalRk1, hasRet1, smap, dmap, lnm, null, al_wrap((lamDepth + 1n)), 0n, 0n)),
          tr(xanVcEquivTrapFrom(body2, lamEnv2, body1, lamEnv1, stL, gLam, finalRk1, hasRet1, lnm))
        ), cons(
          true,
          xanStBumpVc(st, al_wrap((al_wrap((head(er) + head(tr))) + 1n)), al_wrap((al_wrap((tail(er) + tail(tr))) + 1n)))
        ));
      }
    }
  } else if (al_truthy(xanKindDecidableEqP(sk1, smap, dmap, new Map()))) {
    const dr = xanStCheckDead(xanStAddTne(st, id1, id2));
    if (al_eq(head(dr), sym("dead"))) {
      return cons(true, xanStBumpVc(st, 1n, 1n));
    } else if (al_eq(head(dr), sym("kernel-err"))) {
      return cons(null, tail(dr));
    } else {
      return cons(
        null,
        ("Equivalence failed in " + String(nm) + ": could not prove optimized value equals original")
      );
    }
  } else {
    return cons(null, ("Equivalence failed in " + String(nm) + ": unmodeled float/opaque equivalence"));
  }
}

/** Verify each optimized exit branch matches an original exit branch's type, fix61 range, and certified value equality. */
function xanVcCheckEquivBrs2(id1, k1, brs2, gEq, retK, retGuardedP, smap, dmap, nm, polyOk, lamDepth, vcAcc, certAcc) {
  if ((brs2 === null)) {
    return cons(true, cons(vcAcc, certAcc));
  } else {
    const b2 = head(brs2);
    const id2 = al_at(b2, 0n);
    const k2 = al_at(b2, 1n);
    const st2 = al_at(b2, 2n);
    if ((!(al_truthy(xanKindGuardCompatP(k2, retK, null)) &&
      (al_truthy(xanKindCompatP(xanStripUtd(k1), xanStripUtd(k2))) ||
        al_truthy(xanKindCompatP(xanStripUtd(k2), xanStripUtd(k1))))))) {
      return cons(null, ("Equivalence failed in " + String(nm) + ": optimized branch type mismatch"));
    } else {
      return xanLetOk((st2b(xanVcCheckRetValue(id2, k2, retK, retGuardedP, st2, ("opt " + String(nm)))))(sf(xanVcProveValEq(st2b, id1, k1, id2, k2, gEq, smap, dmap, nm, polyOk, lamDepth))), xanVcCheckEquivBrs2(id1, k1, tail(brs2), gEq, retK, retGuardedP, smap, dmap, nm, polyOk, lamDepth, al_wrap((vcAcc + al_at(sf, 6n))), al_wrap((certAcc + al_at(sf, 7n)))));
    }
  }
}

/** For each original exit branch, symbolically run the optimized body in the same path state and prove value equality. */
function xanVcCheckEquivBrs1(brs1, body2, env0, gEq, retK, retGuardedP, smap, dmap, nm, polyOk, lamDepth, vcAcc, certAcc) {
  if ((brs1 === null)) {
    return cons(true, cons(vcAcc, certAcc));
  } else {
    const b1 = head(brs1);
    const id1 = al_at(b1, 0n);
    const k1 = al_at(b1, 1n);
    const st1 = al_at(b1, 2n);
    return xanLetOk((rrng(xanVcCheckRetValue(id1, k1, retK, retGuardedP, st1, ("orig " + String(nm)))))(
      br2(xanVcEvalProgn(body2, env0, xanStWithEvs(rrng, xanStEvs(rrng), true), gEq, retK)),
      er(xanVcCheckEquivBrs2(id1, k1, br2, gEq, retK, retGuardedP, smap, dmap, nm, polyOk, lamDepth, 0n, 0n))
    ), xanVcCheckEquivBrs1(tail(brs1), body2, env0, gEq, retK, retGuardedP, smap, dmap, nm, polyOk, lamDepth, al_wrap((vcAcc + head(er))), al_wrap((certAcc + tail(er)))));
  }
}

/** Prove behavioral equivalence between original and optimized function bodies across every narrowed requires entry pair. */
function xanVcProveEquivOnSts(body1, body2, reqEsts, gEq, retK, retGuardedP, smap, dmap, nm, polyOk, vcAcc, certAcc) {
  if ((reqEsts === null)) {
    return cons(true, cons(vcAcc, certAcc));
  } else {
    const es = head(reqEsts);
    const env1 = head(es);
    const st1 = tail(es);
    return xanLetOk((br1(xanVcEvalProgn(body1, env1, st1, gEq, retK)))(er(xanVcCheckEquivBrs1(br1, body2, env1, gEq, retK, retGuardedP, smap, dmap, nm, polyOk, 0n, 0n, 0n))), xanVcProveEquivOnSts(body1, body2, tail(reqEsts), gEq, retK, retGuardedP, smap, dmap, nm, polyOk, al_wrap((vcAcc + head(er))), al_wrap((certAcc + tail(er)))));
  }
}

/**
 * Trap-equivalence reverse pass: run body-a in normal mode and re-run body-b in check mode from every exit, so every
 * runtime check body-b performs is justified by body-a (body-b never traps on an input where body-a returns).
 */
function xanVcEquivTrapPass(bodyA, bodyB, reqEsts, gEq, retK, retGuardedP, nm, vcAcc, certAcc) {
  if ((reqEsts === null)) {
    return cons(true, cons(vcAcc, certAcc));
  } else {
    const es = head(reqEsts);
    const env1 = head(es);
    const st1 = tail(es);
    return xanLetOk((er(xanVcEquivTrapFrom(bodyA, env1, bodyB, env1, st1, gEq, retK, retGuardedP, nm)))(), xanVcEquivTrapPass(bodyA, bodyB, tail(reqEsts), gEq, retK, retGuardedP, nm, al_wrap((vcAcc + head(er))), al_wrap((certAcc + tail(er)))));
  }
}

/**
 * One reverse trap pass from one entry state: body-a runs in normal mode under env-a, then body-b re-runs in check mode
 * under env-b from each of its exits (top-level bodies share one env; alpha-renamed lambda bodies keep their own).
 */
function xanVcEquivTrapFrom(bodyA, envA, bodyB, envB, st, gEq, retK, retGuardedP, nm) {
  return xanLetOk((bra(xanVcEvalProgn(bodyA, envA, st, gEq, retK)))(), xanVcEquivTrapBrs(bra, bodyB, envB, gEq, retK, retGuardedP, nm, 0n, 0n));
}

/**
 * Log body-a's return guard on each exit branch, then re-run body-b from it in check mode (its return guards included);
 * `ret-guarded-p` says whether that return guard exists at all (never for `def -> (values ...)` or unannotated lambdas).
 */
function xanVcEquivTrapBrs(bra, bodyB, env0, gEq, retK, retGuardedP, nm, vcAcc, certAcc) {
  if ((bra === null)) {
    return cons(true, cons(vcAcc, certAcc));
  } else {
    const b = head(bra);
    return xanLetOk((rr(xanVcCheckRetValue(al_at(b, 0n), al_at(b, 1n), retK, retGuardedP, al_at(b, 2n), ("trap pass " + String(nm)))))(
      brb(xanVcEvalProgn(bodyB, env0, xanStWithEvs(rr, xanStEvs(rr), true), gEq, retK)),
      cr(xanVcEquivTrapRets(brb, retK, retGuardedP, nm, 0n, 0n))
    ), xanVcEquivTrapBrs(tail(bra), bodyB, env0, gEq, retK, retGuardedP, nm, al_wrap((vcAcc + head(cr))), al_wrap((certAcc + tail(cr)))));
  }
}

/** Justify the return-guard trap events of every check-mode exit branch of the re-run body. */
function xanVcEquivTrapRets(brs, retK, retGuardedP, nm, vcAcc, certAcc) {
  if ((brs === null)) {
    return cons(true, cons(vcAcc, certAcc));
  } else {
    const b = head(brs);
    return xanLetOk((sr(xanVcCheckRetValue(al_at(b, 0n), al_at(b, 1n), retK, retGuardedP, al_at(b, 2n), ("trap pass " + String(nm)))))(), xanVcEquivTrapRets(tail(brs), retK, retGuardedP, nm, al_wrap((vcAcc + al_at(sr, 6n))), al_wrap((certAcc + al_at(sr, 7n)))));
  }
}

/** Set up shared symbolic parameters and deterministic uninterpreted callees to prove one rewritten defun equivalent. */
function xanVcProveDefunEquiv(d1, d2, sig, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, normAmap) {
  const nm = al_at(d1, 0n);
  const pnames = al_at(sig, 0n);
  const pkinds = al_at(sig, 1n);
  const retK = al_at(sig, 2n);
  const retGuardedP = al_bool((!al_truthy(xanValuesKindP(retK))));
  const reqs = al_at(sig, 3n);
  const body1 = al_at(d1, 9n);
  const body2 = al_at(d2, 9n);
  const fnTps = al_at(d1, 10n);
  const fnEps = al_at(d1, 11n);
  const polyOk = (
    al_eq(retK, sym("int"))
      ? (
        pairp(body1)
          ? (
            (tail(body1) === null)
              ? (
                pairp(body2)
                  ? (
                    (tail(body2) === null)
                      ? xanKCheckPolyLaw(pnames, xanStripFxPoly(head(body1)), xanStripFxPoly(head(body2)))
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
  const st0 = xanStInit();
  const pv = xanVcAllocParams(pnames, pkinds, 0n, st0, new Map(), null, null, true);
  const st1 = al_at(pv, 0n);
  const env0 = al_at(pv, 1n);
  const pids = al_at(pv, 2n);
  const adtPs = al_at(pv, 3n);
  const tpBind = ((fnTps === null) ? null : xanBindFnTparams(fnTps, new Map()));
  const tctx = [tmap, normAmap, tpBind, xanModBindSyms(fnTps, new Map()), xanModBindSyms(fnEps, new Map())];
  const gCt = [smap, dmap, vmap, fnmap, tsigs, cg, null, pids, null, adtPs, 0n, sopmap, tctx];
  const gEq = [smap, dmap, vmap, fnmap, tsigs, cg, null, pids, null, adtPs, 4n, sopmap, tctx];
  return xanLetOk((reqEsts(xanVcAssumeRequiresEsts(reqs, env0, st1, gCt)))(), (
    (reqEsts === null)
      ? cons(null, ("Equivalence error in " + String(nm) + ": requires precondition is unsatisfiable"))
      : xanLetOk((p1(xanEquivErrIn(nm, xanVcProveEquivOnSts(body1, body2, reqEsts, gEq, retK, retGuardedP, smap, dmap, nm, polyOk, 0n, 0n))))(p2(xanEquivErrIn(nm, xanVcEquivTrapPass(body2, body1, reqEsts, gEq, retK, retGuardedP, nm, 0n, 0n)))), cons(true, cons(al_wrap((head(p1) + head(p2))), al_wrap((tail(p1) + tail(p2))))))
  ));
}

/** Name the function in a trap-model equivalence failure ("runtime check ..." becomes "Equivalence failed in f: ..."). */
function xanEquivErrIn(nm, r) {
  if (((head(r) === null) &&
    stringp(tail(r)) &&
    (al_len(tail(r)) >= 14n) &&
    al_equal(al_sub(tail(r), 0n, 14n), "runtime check "))) {
    return cons(null, ("Equivalence failed in " + String(nm) + ": " + tail(r)));
  } else {
    return r;
  }
}

/** Verify and prove equivalence for a modified effect-polymorphic (!e) function whose original and optimized bodies are both pure. */
function xanVcProvePureEffPolyEquiv(d1, d2, p1, p2) {
  const nm = al_at(d1, 0n);
  const smap = al_at(p1, 0n);
  const dmap = al_at(p1, 1n);
  const vmap = al_at(p1, 2n);
  const fnmap1 = al_at(p1, 4n);
  const tsigs1 = al_at(p1, 6n);
  const cg1 = al_at(p1, 7n);
  const sopmap = al_at(p1, 8n);
  const rec1 = al_at(p1, 9n);
  const tmap = al_at(p1, 10n);
  const normAmap = al_at(p1, 11n);
  const allowed1 = al_at(p1, 12n);
  const effects1 = al_at(p1, 13n);
  const fnmap2 = al_at(p2, 4n);
  const tsigs2 = al_at(p2, 6n);
  const cg2 = al_at(p2, 7n);
  const tmap2 = al_at(p2, 10n);
  const normAmap2 = al_at(p2, 11n);
  const allowed2 = al_at(p2, 12n);
  const effects2 = al_at(p2, 13n);
  const bnd = xanModBindSyms(al_at(d1, 1n), new Map());
  const tpSet = xanModBindSyms(al_at(d1, 10n), new Map());
  const epSet = xanModBindSyms(al_at(d1, 11n), new Map());
  const tctx = [tmap, normAmap, tpSet, epSet];
  const tctx2 = [tmap2, normAmap2, tpSet, epSet];
  const name = String(nm);
  if (((al_at(d1, 11n) === null) || al_truthy(al_at(d1, 12n)))) {
    return cons(
      null,
      ("Equivalence failed in " + name + ": cannot prove equivalence of modified effectful or variadic function")
    );
  } else {
    return xanLetOk((sig(xanTryBuildTsigCore(d1, smap, dmap, rec1, true)))(), (
      (sig === null)
        ? cons(
          null,
          ("Equivalence failed in " + name + ": cannot prove equivalence of modified untyped effectful function")
        )
        : xanLetOk((_a1r(
          (
            (al_at(d1, 6n) === null)
              ? cons(true, null)
              : xanAuditExprList(al_at(d1, 6n), bnd, ("requires of " + name), allowed1, effects1, dmap, smap, vmap, tctx)
          )
        ))(
          _a1e(
            (
              (al_at(d1, 7n) === null)
                ? cons(true, null)
                : xanAuditExprList(al_at(d1, 7n), mapPut(bnd, sym("result"), true), ("ensures of " + name), allowed1, effects1, dmap, smap, vmap, tctx)
            )
          ),
          _a1d(
            (
              (al_at(d1, 8n) === null)
                ? cons(true, null)
                : xanAuditExprList(al_at(d1, 8n), bnd, ("decreases of " + name), allowed1, effects1, dmap, smap, vmap, tctx)
            )
          ),
          _a1b(xanAuditExprList(al_at(d1, 9n), bnd, name, allowed1, effects1, dmap, smap, vmap, tctx)),
          _a2b(xanAuditExprList(al_at(d2, 9n), bnd, ("opt " + name), allowed2, effects2, dmap, smap, vmap, tctx2)),
          _v1(xanVcVerifyTypedDefun(d1, sig, smap, dmap, vmap, fnmap1, tsigs1, cg1, sopmap, tmap, normAmap)),
          _v2(xanVcVerifyTypedDefun(d2, sig, smap, dmap, vmap, fnmap2, tsigs2, cg2, sopmap, tmap2, normAmap2))
        ), xanVcProveDefunEquiv(d1, d2, sig, smap, dmap, vmap, fnmap1, tsigs1, cg1, sopmap, tmap, normAmap))
    ));
  }
}

/** Verify that a function's name, parameters, types, capabilities, and contracts are unchanged by optimization. */
function xanDefunSigEqualP(d1, d2) {
  return (
    al_eq(al_at(d1, 0n), al_at(d2, 0n)) &&
    (
      al_equal(al_at(d1, 1n), al_at(d2, 1n)) &&
      (
        al_equal(al_at(d1, 2n), al_at(d2, 2n)) &&
        (
          al_equal(al_at(d1, 3n), al_at(d2, 3n)) &&
          (
            al_eq(al_at(d1, 4n), al_at(d2, 4n)) &&
            (
              al_equal(al_at(d1, 5n), al_at(d2, 5n)) &&
              (
                al_equal(al_at(d1, 6n), al_at(d2, 6n)) &&
                (
                  al_equal(al_at(d1, 7n), al_at(d2, 7n)) &&
                  (
                    al_equal(al_at(d1, 8n), al_at(d2, 8n)) &&
                    (
                      al_equal(al_at(d1, 10n), al_at(d2, 10n)) &&
                      (al_equal(al_at(d1, 11n), al_at(d2, 11n)) && al_eq(al_at(d1, 12n), al_at(d2, 12n)))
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

/** Check signature invariance on every defun and prove semantic equivalence for every defun whose body changed. */
function xanVerifyOptEquivDefuns(ds1, ds2, p1, p2, rwCnt, vcAcc, certAcc) {
  if ((ds1 === null)) {
    return cons(true, [rwCnt, vcAcc, certAcc]);
  } else {
    const d1 = head(ds1);
    const d2 = head(ds2);
    const nm = al_at(d1, 0n);
    if ((!(al_truthy(xanDefunSigEqualP(d1, d2))))) {
      return xanErrCat("Equivalence failed: signature or contract changed for ", String(nm));
    } else if (al_equal(al_at(d1, 9n), al_at(d2, 9n))) {
      return xanVerifyOptEquivDefuns(tail(ds1), tail(ds2), p1, p2, rwCnt, vcAcc, certAcc);
    } else {
      const tsigs1 = al_at(p1, 6n);
      const tsigs2 = al_at(p2, 6n);
      if (al_eq(al_at(d1, 4n), sym("effect"))) {
        return xanLetOk((eqr(xanVcProvePureEffPolyEquiv(d1, d2, p1, p2)))(), xanVerifyOptEquivDefuns(tail(ds1), tail(ds2), p1, p2, al_wrap((rwCnt + 1n)), al_wrap((vcAcc + head(eqr))), al_wrap((certAcc + tail(eqr)))));
      } else if ((!(tsigs1.has(nm) && tsigs2.has(nm)))) {
        return cons(
          null,
          ("Equivalence failed in " + String(nm) + ": cannot prove equivalence of modified untyped function")
        );
      } else {
        return xanLetOk((eqr(xanVcProveDefunEquiv(d1, d2, tsigs1.get(nm), al_at(p1, 0n), al_at(p1, 1n), al_at(p1, 2n), al_at(p1, 4n), tsigs1, al_at(p1, 7n), al_at(p1, 8n), al_at(p1, 10n), al_at(p1, 11n))))(), xanVerifyOptEquivDefuns(tail(ds1), tail(ds2), p1, p2, al_wrap((rwCnt + 1n)), al_wrap((vcAcc + head(eqr))), al_wrap((certAcc + tail(eqr)))));
      }
    }
  }
}

/** Verify all defuns and laws in a prepared program AST so all callees are proven total and contract-sound. */
function xanVerifyPreparedProg(p) {
  const smap = al_at(p, 0n);
  const dmap = al_at(p, 1n);
  const vmap = al_at(p, 2n);
  const defuns = al_at(p, 3n);
  const fnmap = al_at(p, 4n);
  const laws = al_at(p, 5n);
  const tsigs = al_at(p, 6n);
  const cg = al_at(p, 7n);
  const sopmap = al_at(p, 8n);
  const tmap = al_at(p, 10n);
  const normAmap = al_at(p, 11n);
  return xanLetOk((vdr(xanVerifyAllDefuns(defuns, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, al_at(p, 9n), tmap, normAmap, 0n, 0n, 0n)))(), xanVerifyAllLaws(laws, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, normAmap, 0n, 0n, 0n));
}

/** Master --equiv-orig driver: verify both original and optimized programs and certify equivalence of every rewrite. */
/** @param {string} origSrc @param {string} optSrc @returns {XanResPair} */
function xanVerifyOptEquiv(origSrc, optSrc) {
  return xanLetOk(pr1(xanParseLisp(origSrc))(
    pr2(xanParseLisp(optSrc)),
    p1r(xanPrepareForms(pr1)),
    p2r(xanPrepareForms(pr2))
  ), (() => {
    const p1 = p1r;
    const p2 = p2r;
    const ds1 = al_at(p1, 3n);
    const ds2 = al_at(p2, 3n);
    if ((!(al_equal(al_at(p1, 0n), al_at(p2, 0n))))) {
      return cons(null, "Equivalence failed: struct definitions differ between original and optimized");
    } else if ((!(al_equal(al_at(p1, 1n), al_at(p2, 1n))))) {
      return cons(null, "Equivalence failed: data definitions differ between original and optimized");
    } else if ((!(al_equal(al_at(p1, 5n), al_at(p2, 5n))))) {
      return cons(null, "Equivalence failed: law definitions differ between original and optimized");
    } else if ((!(al_equal(al_at(p1, 10n), al_at(p2, 10n)) && al_equal(al_at(p1, 11n), al_at(p2, 11n))))) {
      return cons(null, "Equivalence failed: type alias definitions differ between original and optimized");
    } else if ((!(xanProperListLen(ds1) === xanProperListLen(ds2)))) {
      return cons(null, "Equivalence failed: defun count differs between original and optimized");
    } else {
      return xanLetOk(vp1(xanVerifyPreparedProg(p1))(
        vp2(xanVerifyPreparedProg(p2)),
        v(xanVerifyOptEquivDefuns(ds1, ds2, p1, p2, 0n, 0n, 0n))
      ), cons(true, [xanProperListLen(ds1), al_at(v, 0n), al_at(v, 1n), al_at(v, 2n)]));
    }
  })());
}

/** Print a [PASS]/[FAIL] self-test result line and return its boolean outcome. */
/** @caps !io */
function xanStReport(name, pass, detail) {
  print(((al_truthy(pass) ? "[PASS] " : "[FAIL] ") + name + " -- " + detail));
  return pass;
}

/** Assert that every adversarial source program in a list is rejected by xan-verify-source. */
/** @param {XanStrList} srcs @param {bigint} idx @returns {XanResPair} */
function xanStAllRejected(srcs, idx) {
  if ((srcs === null)) {
    return cons(true, idx);
  } else {
    const r = xanVerifySource(head(srcs));
    if ((head(r) === null)) {
      return xanStAllRejected(tail(srcs), al_wrap((idx + 1n)));
    } else {
      return cons(null, ("case #" + String(idx) + " unexpectedly PASSED: " + head(srcs)));
    }
  }
}

/** Assert that the direct CG candidate shares the kernel's exact arithmetic and indexing. */
// local
/** @returns {boolean} */
function xanStDirectCg() {
  const big = 1152921504606846976n;
  const h1 = cons(big, [cons(0n, 1n), cons(1n, -2n)]);
  const h2 = cons((1n - big), [cons(0n, -1n), cons(1n, 2n)]);
  const zeroSum = cons((0n - big), tail(h2));
  const hyps = [h1, xanLinConst(0n), h2];
  const cert = xanSQuickCg(hyps);
  return (
    (!(cert === null))
      ? (
        al_truthy(xanKCheckRefutation(hyps, null, null, new Map(), cert, 0n))
          ? (
            (xanSQuickCg([h1, zeroSum]) === null)
              ? (
                (!(al_truthy(xanKCheckRefutation([h1, xanLinConst(0n), zeroSum], null, null, new Map(), cert, 0n))))
                  ? xanKCheckRefutation([xanLinConst(big)], null, null, new Map(), xanSQuickCg([xanLinConst(big)]), 0n)
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Exercise the solver's compact keys, exact fallback, and first-contradiction bank indexing. */
// local
/** @returns {boolean} */
function xanStSolverKeys() {
  const vmax = xanFxMax();
  const unit = tail(xanLinVar(vmax));
  const nonunit = [cons(0n, 1152921504606846976n)];
  const mixed = [cons(0n, -1n), cons(1n, 1n)];
  const hyps = [xanLinVar(0n), xanLinConst(7n), xanLinConst(8n)];
  const first = xanSLoadHyps(hyps, 0n, new Map(), null);
  return (
    al_eq(xanSCsKey(unit), vmax)
      ? (
        al_eq(xanSCsOppositeKey(vmax), xanFxMin())
          ? (
            al_eq(xanSCsOppositeKey(xanFxMin()), vmax)
              ? (
                al_eq(xanSCsKey(tail(xanLinVar(0n))), 0n)
                  ? (
                    al_eq(xanSCsKey(tail(xanLinVarC(0n, -1n))), -1n)
                      ? (
                        al_equal(xanSCsOppositeKey(xanSCsKey(nonunit)), [cons(0n, -1152921504606846976n)])
                          ? (
                            al_equal(xanSCsOppositeKey(xanSCsKey(mixed)), [cons(0n, 1n), cons(1n, -1n)])
                              ? (
                                al_eq(head(first), 1n)
                                  ? (
                                    al_truthy(xanKCheckRefutation(hyps, null, null, new Map(), [sym("cg"), null, head(first)], 0n))
                                      ? xanStDirectCg()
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

/** Test 1: Independent Kernel Forgery Rejection (direct attacks on xan-k-check-*) */
/** @caps !io */
function xanStKernelForgeries() {
  const terms0 = mapPut(mapPut(mapPut(new Map(), 0n, [sym("var"), "x", sym("int")]), 1n, [sym("var"), "y", sym("int")]), 2n, [sym("mul"), 0n, 1n]);
  const terms1 = mapPut(mapPut(mapPut(mapPut(terms0, 3n, [sym("var"), "v", sym("i64vec")]), 4n, [sym("app"), sym("vlen"), [3n], sym("int")]), 5n, [sym("app"), cons(sym("vset"), sym("i64vec")), [3n, 0n, 1n], sym("i64vec")]), 6n, [sym("app"), cons(sym("vref"), sym("i64vec")), [5n, 0n], sym("int")]);
  const h0 = xanLinVarC(0n, -1n);
  const h1 = xanLinVarC(1n, -1n);
  const h2 = xanLinAdd(xanLinVar(0n), xanLinConst(-10n));
  const hyps = [h0, h1, h2];
  const a1 = xanKCheckRefutation(hyps, null, null, terms1, [sym("cg"), [[sym("comb"), [cons(0n, -1n), cons(2n, -1n)]]], 3n], 0n);
  const a2 = xanKCheckRefutation(hyps, null, null, terms1, [sym("cg"), [[sym("comb"), [cons(0n, 0n)]]], 3n], 0n);
  const a3 = xanKCheckRefutation(hyps, null, null, terms1, [sym("cg"), [[sym("comb"), [cons(99n, 1n)]]], 3n], 0n);
  const a4 = xanKCheckRefutation(hyps, null, null, terms1, [sym("cg"), [[sym("div"), 0n, 2n]], 3n], 0n);
  const a5 = xanKCheckRefutation(hyps, null, null, terms1, [sym("cg"), [[sym("div"), 0n, 0n]], 3n], 0n);
  const a6 = xanKCheckRefutation(hyps, null, null, terms1, [sym("cg"), [[sym("div"), 0n, -1n]], 3n], 0n);
  const a7 = xanKCheckRefutation(hyps, null, null, terms1, [sym("cg"), null, 0n], 0n);
  const a8 = xanKCheckRefutation(hyps, null, null, terms1, [sym("cg"), [[sym("mccormick"), 0n, 0n, 1n]], 3n], 0n);
  const a9 = xanKCheckRefutation(hyps, null, null, terms1, [sym("cg"), [[sym("mul-sq"), 2n]], 3n], 0n);
  const a10 = xanKCheckRefutation(hyps, null, null, terms1, [sym("split"), xanLinVar(3n), 0n, [sym("cg"), null, 0n], [sym("cg"), null, 0n]], 0n);
  const a11 = xanKCheckRefutation(hyps, [cons(0n, 1n)], null, terms1, [sym("teq-contra"), 0n, 1n, [sym("hyp")]], 0n);
  const a12 = xanKCheckTeq(hyps, null, terms1, [sym("vec-ref-set-same"), [sym("refl"), 0n], 4n, [sym("cg"), null, 0n], [sym("cg"), null, 0n]], 6n, 1n, 0n);
  const a13 = xanKCheckPolyLaw([sym("x"), sym("y")], [sym("+"), [sym("*"), sym("x"), sym("y")], 1n], [sym("+"), [sym("*"), sym("x"), sym("y")], 2n]);
  const a14 = xanKCheckPolyLaw([true], true, true);
  const a15 = xanKCheckPolyLaw([sym("x"), sym("x")], sym("x"), sym("x"));
  const a16 = xanKCheckPolyLaw([sym("x")], [sym("let"), [[sym("+"), 99n]], [sym("+"), 1n, 2n]], 3n);
  const a17 = xanKCheckRefutation(hyps, null, null, terms1, [sym("cg"), null, 100000000000000000000n], 0n);
  const a18 = xanKCheckRefutation(hyps, null, null, terms1, [sym("cg"), cons([sym("div"), 0n, 2n], 99n), 0n], 0n);
  const terms2 = mapPut(mapPut(mapPut(mapPut(terms1, 7n, [sym("var"), "f", sym("float")]), 8n, [sym("var"), "fv", sym("f32vec")]), 9n, [sym("app"), cons(sym("vset"), sym("f32vec")), [8n, 0n, 7n], sym("f32vec")]), 10n, [sym("app"), cons(sym("vref"), sym("f32vec")), [9n, 0n], sym("float")]);
  const a19 = xanKCheckTeq(hyps, null, terms2, [sym("eq-from-lin"), [sym("cg"), null, 0n], [sym("cg"), null, 0n]], 0n, 7n, 0n);
  const a20 = xanKCheckTeq(hyps, null, terms2, [
    sym("vec-ref-set-same"),
    [sym("refl"), 0n],
    4n,
    [sym("cg"), [[sym("comb"), [cons(0n, 1n)]]], 3n],
    [sym("cg"), [[sym("comb"), [cons(0n, 1n)]]], 3n]
  ], 10n, 7n, 0n);
  const a21 = xanKCheckRefutation(null, null, [cons(0n, 1n)], terms1, [sym("teq-contra"), 100000000000000000000n, 1n, [sym("refl"), 1n]], 0n);
  const a22 = al_bool((!(xanLinCoeff([cons(0n, 1n)], 100000000000000000000n) === 0n)));
  const a23 = al_bool((xanLinMergeCoeffs([cons(0n, 1n)], [cons(100000000000000000000n, 1n)], null) === null));
  const hOdd1 = xanLinAdd(xanLinVarC(0n, 2n), xanLinConst(-1n));
  const hOdd2 = xanLinAdd(xanLinVarC(0n, -2n), xanLinConst(1n));
  const validCg = xanKCheckRefutation([hOdd1, hOdd2], null, null, terms1, [
    sym("cg"),
    [[sym("div"), 0n, 2n], [sym("div"), 1n, 2n], [sym("comb"), [cons(2n, 1n), cons(3n, 1n)]]],
    4n
  ], 0n);
  const validD3 = xanKCheckPolyLaw([sym("x"), sym("y")], [sym("*"), sym("y"), [sym("+"), sym("x"), [sym("*"), sym("x"), sym("x")]]], [sym("*"), [sym("+"), sym("x"), [sym("*"), sym("x"), sym("x")]], sym("y")]);
  const allRej = (
    (a1 === null)
      ? (
        (a2 === null)
          ? (
            (a3 === null)
              ? (
                (a4 === null)
                  ? (
                    (a5 === null)
                      ? (
                        (a6 === null)
                          ? (
                            (a7 === null)
                              ? (
                                (a8 === null)
                                  ? (
                                    (a9 === null)
                                      ? (
                                        (a10 === null)
                                          ? (
                                            (a11 === null)
                                              ? (
                                                (a12 === null)
                                                  ? (
                                                    (a13 === null)
                                                      ? (
                                                        (a14 === null)
                                                          ? (
                                                            (a15 === null)
                                                              ? (
                                                                (a16 === null)
                                                                  ? (
                                                                    (a17 === null)
                                                                      ? (
                                                                        (a18 === null)
                                                                          ? (
                                                                            (a19 === null)
                                                                              ? (
                                                                                (a20 === null)
                                                                                  ? (
                                                                                    (a21 === null)
                                                                                      ? (
                                                                                        (a22 === null)
                                                                                          ? (
                                                                                            (a23 === null)
                                                                                              ? (al_truthy(validCg) ? (al_truthy(validD3) ? xanStSolverKeys() : null) : null)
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
  return xanStReport("kernel-forgeries-rejected", allRej, (
    al_truthy(allRej)
      ? "rejected=23/23 valid_cg=t valid_deg3=t"
      : "a forged certificate was accepted or valid proof failed"
  ));
}

/** Test 2: Contracts (clamp, abs, max2, half-nonneg, plet, vectors, lists, fdiv-neg, fxshl) */
/** @caps !io */
function xanStContracts() {
  const src = ("(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n" + "  (requires (<= lo hi))\n" + "  (ensures (and (>= result lo) (<= result hi)))\n" + "  (if (< x lo) lo (if (> x hi) hi x)))\n" + "(def abs-val ((x i64)) -> i64\n" + "  (requires (> x -1152921504606846976))\n" + "  (ensures (>= result 0))\n" + "  (if (< x 0) (- 0 x) x))\n" + "(def max2 ((a i64) (b i64)) -> i64\n" + "  (ensures (and (>= result a) (>= result b)))\n" + "  (if (>= a b) a b))\n" + "(def half-nonneg ((n i64)) -> i64\n" + "  (requires (>= n 0))\n" + "  (ensures (>= result 0))\n" + "  (/ n 2))\n" + "(def div-neg-const () -> i64\n" + "  (ensures (and (= result -4) (= (mod 7 -2) -1)))\n" + "  (/ 7 -2))\n" + "(def plet-contract ((x i64)) -> i64\n" + "  (requires (< x 1152921504606846975))\n" + "  (ensures (= result (let ((x 1) (y x)) (+ x y))))\n" + "  (let ((x 1) (y x)) (+ x y)))\n" + "(def sum-empty ((v i64-vec)) -> i64\n" + "  (requires (= (i64-vec-len v) 0))\n" + "  (ensures (= result 0))\n" + "  (i64-vec-sum v))\n" + "(def u8-sum-ok ((v u8-vec)) -> i64\n" + "  (ensures (>= result 0))\n" + "  (u8-vec-sum v))\n" + "(def fxshl-ok ((x i64)) -> i64\n" + "  (requires (and (>= x -1000) (<= x 1000)))\n" + "  (ensures (= result (* x 4)))\n" + "  (fxshl x 2))\n" + "(def make-len ((n i64)) -> i64\n" + "  (requires (and (>= n 0) (<= n 33554432)))\n" + "  (ensures (= result n))\n" + "  (i64-vec-len (i64-vec-make n 7)))\n" + "(def wide-vec-len () -> i64\n" + "  (ensures (= result 1))\n" + "  (i64-vec-len (i64-vec-set (i64-vec-make 1 9223372036854775807) 0 -9223372036854775808)))\n" + "(def set-len ((v i64-vec) (i i64) (x i64)) -> i64\n" + "  (requires (and (>= i 0) (< i (i64-vec-len v)) (>= x -1000) (<= x 1000)))\n" + "  (ensures (= result (i64-vec-len v)))\n" + "  (i64-vec-len (i64-vec-set v i x)))\n" + "(def ref-set-same ((v i64-vec) (x i64)) -> i64\n" + "  (requires (and (> (i64-vec-len v) 0) (>= x -1000) (<= x 1000)))\n" + "  (ensures (= result x))\n" + "  (i64-vec-ref (i64-vec-set v 0 x) 0))\n" + "(def list-nonneg ((xs (list i64))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (length xs))\n" + "(def list-empty-len ((xs (list i64))) -> i64\n" + "  (requires (null xs))\n" + "  (ensures (= result 0))\n" + "  (len xs))\n" + "(def safe-div-mod ((a i64) (d i64)) -> i64\n" + "  (requires (> d 0))\n" + "  (ensures (and (>= result 0) (< result d)))\n" + "  (mod a d))\n" + "(def thread-arith ((x i64)) -> i64\n" + "  (requires (and (>= x 0) (<= x 1000)))\n" + "  (ensures (= result (+ (* x 2) 2)))\n" + "  (->> x (+ 1) (* 2)))\n" + "(def thread-hygiene ((__th_1 i64)) -> i64\n" + "  (requires (and (>= __th_1 0) (<= __th_1 1000)))\n" + "  (ensures (= result (+ __th_1 3)))\n" + "  (->> __th_1 (+ 1) (+ 2)))\n" + "(def thread-inline-ref ((x i64 (and (->> x (<= 0)) (<= x 1000)))) -> (i64 (->> result (<= 2)))\n" + "  (->> x (+ 2)))\n" + "(def vec-lit-let () -> i64 (ensures (= result 1)) (let ((v #(1 2))) 1))\n" + "(def vec-lit-len () -> i64 (ensures (= result 2)) (len #(1 2)))\n" + "(def vec-lit-form-len () -> i64 (ensures (= result 2)) (len (__xa_vec_lit 1 \"a\")))\n" + "(def vec-lit-empty-len () -> i64 (ensures (= result 0)) (length #()))\n");
  const r = xanVerifySource(src);
  return xanStReport("contracts-lia-vec-div", head(r), (
    al_truthy(head(r))
      ? (() => {
        const v = tail(r);
        return ("defuns=" + String(al_at(v, 0n)) + " specs=" + String(al_at(v, 1n)) + " vcs=" + String(al_at(v, 3n)) + " kernel_certs=" + String(al_at(v, 4n)));
      })()
      : tail(r)
  ));
}

/** Test 3: ADTs, Structural Induction, Recursive Decreases, Non-Linear McCormick & Lex Decreases */
/** @caps !io */
function xanStRecAdt() {
  const src = ("(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n" + "(def eval-expr ((e Expr)) -> i64\n" + "  (ensures (and (>= result -1000000) (<= result 1000000)))\n" + "  (match e\n" + "    ((Lit n) (if (< n -1000000) -1000000 (if (> n 1000000) 1000000 n)))\n" + "    ((Add a b) (let ((s (+ (eval-expr a) (eval-expr b))))\n" + "                 (if (< s -1000000) -1000000 (if (> s 1000000) 1000000 s))))))\n" + "(def size-expr ((e Expr)) -> i64\n" + "  (ensures (and (>= result 1) (<= result 1000000)))\n" + "  (match e\n" + "    ((Lit _) 1)\n" + "    ((Add a b) (let ((s (+ 1 (+ (size-expr a) (size-expr b)))))\n" + "                 (if (> s 1000000) 1000000 s)))))\n" + "(def is-lit ((e Expr)) -> i64\n" + "  (match e ((Lit _) 1) (t 0)))\n" + "(def is-add ((e Expr)) -> i64\n" + "  (match e ((Add _ _) 1) (else 0)))\n" + "(def sum-to ((n i64)) -> i64\n" + "  (requires (and (>= n 0) (<= n 1000000)))\n" + "  (decreases n)\n" + "  (ensures (and (>= result 0) (<= result (* n 1000000))))\n" + "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n" + "(def double-down ((n i64)) -> i64\n" + "  (requires (and (>= n 0) (<= n 1000000000)))\n" + "  (decreases n)\n" + "  (ensures (= result (* 2 n)))\n" + "  (if (<= n 0) 0 (+ 2 (double-down (- n 1)))))\n" + "(def fact ((n i64)) -> i64\n" + "  (requires (and (>= n 0) (<= n 20)))\n" + "  (decreases n)\n" + "  (ensures (and (>= result 1) (<= result 1000000000)))\n" + "  (if (<= n 0) 1 (let ((p (* n (fact (- n 1))))) (if (> p 1000000000) 1000000000 p))))\n" + "(def lex-down ((m i64) (n i64)) -> i64\n" + "  (requires (and (>= m 0) (>= n 0)))\n" + "  (decreases m n)\n" + "  (ensures (>= result 0))\n" + "  (if (= m 0)\n" + "    (if (= n 0) 0 (lex-down 0 (- n 1)))\n" + "    (if (= n 0) (lex-down (- m 1) 5) (lex-down m (- n 1)))))\n" + "(def sq-nonneg ((x i64)) -> i64\n" + "  (requires (and (>= x -100000000) (<= x 100000000)))\n" + "  (ensures (>= result 0))\n" + "  (* x x))\n" + "(data Nat (Z) (S (n Nat)))\n" + "(def nat-lex ((a Nat) (b Nat)) -> i64\n" + "  (ensures (and (>= result 0) (<= result 1000000)))\n" + "  (match a\n" + "    (Z (match b (Z 0) ((S b1) (let ((r (+ 1 (nat-lex (Z) b1)))) (if (> r 1000000) 1000000 r)))))\n" + "    ((S a1) (let ((r (+ 1 (nat-lex a1 (S b))))) (if (> r 1000000) 1000000 r)))))\n" + "(def nl-rsum14 ((v1 i64) (v2 i64) (v3 i64) (v4 i64) (v5 i64) (v6 i64) (v7 i64)\n" + "                (v8 i64) (v9 i64) (v10 i64) (v11 i64) (v12 i64) (v13 i64) (v14 i64)) -> i64\n" + "  (requires (and (>= v1 0) (>= v2 0) (>= v3 0) (>= v4 0) (>= v5 0) (>= v6 0) (>= v7 0)\n" + "                 (>= v8 0) (>= v9 0) (>= v10 0) (>= v11 0) (>= v12 0) (>= v13 0) (>= v14 0)\n" + "                 (<= (+ v1 (+ v2 (+ v3 (+ v4 (+ v5 (+ v6 (+ v7 (+ v8 (+ v9 (+ v10 (+ v11 (+ v12 (+ v13 v14))))))))))))) 5)))\n" + "  (ensures (<= (* v1 v2) 25))\n" + "  (* v1 v2))\n");
  const r = xanVerifySource(src);
  const badRecs = [
    "(def buggy-rec ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (ensures (>= result 0)) (if (= n 0) 0 (+ n (buggy-rec (- n 2)))))",
    "(def no-dec ((n i64)) -> i64 (requires (>= n 0)) (ensures (>= result 0)) (if (= n 0) 0 (no-dec (- n 1))))",
    "(def bad-lex ((m i64) (n i64)) -> i64 (requires (and (>= m 0) (>= n 0))) (decreases m n) (ensures (>= result 0)) (if (= m 0) 0 (bad-lex m (+ n 1))))",
    "(def mut-a ((n i64)) -> i64 (requires (>= n 0)) (ensures (>= result 0)) (if (= n 0) 0 (mut-b (- n 1)))) (def mut-b ((n i64)) -> i64 (requires (>= n 0)) (ensures (>= result 0)) (if (= n 0) 0 (mut-a (- n 1))))",
    "(def mut-nc-a ((n i64)) -> i64 (mut-nc-b n)) (def mut-nc-b ((n i64)) -> i64 (mut-nc-a n))",
    "(data PN (PZ) (PS (n PN))) (def ping-pong ((a PN) (b PN)) -> i64 (ensures (= result 0)) (match a ((PS a1) (ping-pong a1 (PS b))) (PZ (match b ((PS b1) (ping-pong (PS a) b1)) (PZ 0)))))",
    "(def lex-leak ((m i64) (n i64)) -> i64 (requires (and (>= m 0) (>= n 0))) (decreases m n) (ensures (= result 999)) (if (= m 0) 999 (progn (lex-leak (- m 1) 5) 0)))",
    "(def self-req ((n i64)) -> i64 (requires (= (self-req n) 999)) (decreases n) (ensures (= result 999)) (if (= n 0) 0 (self-req (- n 1))))",
    "(def self-ens ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (ensures (and (>= result 0) (= (self-ens n) result))) (if (= n 0) 0 (self-ens (- n 1))))",
    "(def recf ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (ensures (>= result 0)) (if (= n 0) 0 (recf (- n 1)))) (law recf (n) (recf n) 0)"
  ];
  const br = xanStAllRejected(badRecs, 0n);
  const ok = (al_truthy(head(r)) ? head(br) : null);
  return xanStReport("adt-rec-decreases-nonlinear", ok, (al_truthy(ok) ? (() => {
    const v = tail(r);
    return ("specs=" + String(al_at(v, 1n)) + " vcs=" + String(al_at(v, 3n)) + " kernel_certs=" + String(al_at(v, 4n)) + " bad_rec_rejected=" + String(tail(br)));
  })() : ((head(r) === null) ? tail(r) : tail(br))));
}

/**
 * A diamond into a singleton recursive component must keep its callers
 * acyclic. A cycle closed through a contract must still be rejected.
 */
/** @caps !io */
function xanStCallGraph() {
  const diamond = xanVerifySource(("(def entry ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result 0)) (if (= n 0) (left n) (right n)))\n" + "(def right ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result 0)) (leaf n))\n" + "(def left ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result 0)) (leaf n))\n" + "(def leaf ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (ensures (= result 0)) (if (= n 0) 0 (leaf (- n 1))))"));
  const mutual = xanVerifySource(("(def entry ((n i64)) -> i64 (requires (= (middle n) n)) n)\n" + "(def leaf ((n i64)) -> i64 (entry n))\n" + "(def middle ((n i64)) -> i64 (leaf n))"));
  const self = xanVerifySource("(def entry ((n i64)) -> i64 (decreases n) (ensures (= (entry n) result)) n)");
  const untyped = xanVerifySource("(def first (n) (second n)) (def second (n) (first n))");
  const direct = xanVerifySource("(def direct (n) (progn (next n) (direct n))) (def next (n) (leaf n)) (def leaf (n) n)");
  const ok = (
    al_truthy(head(diamond))
      ? (
        al_equal(tail(diamond), [4n, 4n, 0n, 45n, 32n])
          ? (
            (!al_truthy(head(mutual)))
              ? (
                al_truthy(xanStrContainsP(tail(mutual), "in entry: mutually recursive typed function"))
                  ? (
                    (!al_truthy(head(self)))
                      ? (
                        al_truthy(xanStrContainsP(tail(self), "inside requires/ensures/decreases"))
                          ? (
                            (!al_truthy(head(untyped)))
                              ? (
                                al_truthy(xanStrContainsP(tail(untyped), "in first: recursive untyped pure function"))
                                  ? (
                                    (!al_truthy(head(direct)))
                                      ? xanStrContainsP(tail(direct), "in direct: recursive untyped pure function")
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
  return xanStReport("call-graph-recursion", ok, (
    al_truthy(ok)
      ? "diamond certified and typed contract cycles and untyped cycles rejected"
      : ("diamond=" + String(diamond) + " mutual=" + String(mutual) + " self=" + String(self) + " untyped=" + String(untyped) + " direct=" + String(direct))
  ));
}

/** Test 4: Modules, Generics, Inline Refinements, Laws, Guards, Or-Pats, Hygiene */
/** @caps !io */
function xanStModulesLawsParity() {
  const src = ("(module math\n" + "  (export Option None Some Result Ok Err Box make-Box Box-val add-pos)\n" + "  (data (Option a) (None) (Some (val a)))\n" + "  (data (Result o e) (Ok (val o)) (Err (msg e)))\n" + "  (struct (Box a) (val a))\n" + "  (def add-pos ((a i64 (and (> a 0) (< a 1000000000))) (b i64 (and (> b 0) (< b 1000000000)))) -> (i64 (> result 0))\n" + "    (+ a b))\n" + "  (def box-id ((b (Box i64))) -> (Box i64)\n" + "    (make-Box (Box-val b)))\n" + "  (law add-zero (x) (+ x 0) x)\n" + "  (law factor-dist (a b c) (+ (* a b) (* a c)) (* a (+ b c)))\n" + "  (law sq-expand (x) (* (+ x 1) (+ x 1)) (+ (* x x) (+ (* 2 x) 1)))\n" + "  (law deg3-comm (x y) (* y (+ x (* x x))) (* (+ x (* x x)) y))\n" + "  (law let-shadow (x) (let ((x (+ x 1))) x) (+ x 1)))\n" + "(module other (verify-theorem add-zero (x) (+ x 0) x))\n" + "(module a__b\n" + "  (export SBox make-SBox SBox-x mk-sbox OptD NoneD SomeD optd-or Ddu x__y zdu Sdu__t make-Sdu__t Sdu__t-v)\n" + "  (struct SBox (x i64))\n" + "  (struct Sdu__t (v i64))\n" + "  (data OptD (NoneD) (SomeD (v i64)))\n" + "  (data Ddu (x__y (v i64)) (zdu))\n" + "  (def mk-sbox ((v i64 (> v 0))) -> (SBox (> (SBox-x result) 0)) (make-SBox v))\n" + "  (def optd-or ((o OptD) (d i64 (>= d 0))) -> (i64 (>= result 0))\n" + "    (match o (NoneD d) ((SomeD n) (if (> n 0) n 0)))))\n" + "(import a__b :only (OptD NoneD SomeD Ddu x__y zdu Sdu__t make-Sdu__t Sdu__t-v))\n" + "(def use-optd ((o OptD)) -> (i64 (>= result 0))\n" + "  (match o (NoneD 0) ((SomeD n) (if (> n -1152921504606846976) (if (>= n 0) n (- 0 n)) 0))))\n" + "(def use-dunder-var ((d Ddu)) -> i64\n" + "  (ensures (>= result 0))\n" + "  (match d ((x__y v) (if (>= v 0) v 0)) (zdu 0)))\n" + "(def use-dunder-st ((v i64 (> v 0))) -> (Sdu__t (> (Sdu__t-v result) 0)) (make-Sdu__t v))\n" + "(module m_\n" + "  (export Ts make-Ts Ts-x)\n" + "  (struct Ts (x i64)))\n" + "(import m_ :only (Ts make-Ts Ts-x))\n" + "(def use-m-us ((v i64 (> v 0))) -> (Ts (> (Ts-x result) 0)) (make-Ts v))\n" + "(def list-cons-ok () -> (list i64)\n" + "  (ensures (= (len result) 2))\n" + "  (cons 1 (cons 2 nil)))\n" + "(module app\n" + "  (import math :as m :only (add-pos))\n" + "  (export bumped bumped-th)\n" + "  (def inc1 ((x i64 (and (>= x 0) (< x 999999999)))) -> (i64 (>= result 1)) (+ x 1))\n" + "  (def bumped ((x i64 (and (> x 0) (< x 999999999)))) -> (i64 (>= result 2))\n" + "    (m/add-pos x 1))\n" + "  (def bumped-th ((x i64 (and (> x 0) (< x 999999998)))) -> (i64 (>= result 3))\n" + "    (->> x inc1 (m/add-pos 1))))\n" + "(law thread-law (x) (->> x (+ 1) (* 2)) (+ (* 2 x) 2))\n" + "(import math)\n" + "(import app :only (bumped))\n" + "(def io-logger ((msg str)) -> i64 (!io !fs-ro) (print msg) 0)\n" + "(def opt-positive-or ((o (Option i64)) (d i64 (>= d 0))) -> (i64 (>= result 0))\n" + "  (match o (None d) ((Some n) :when (> n 0) n) ((Some _) 0)))\n" + "(def score-result ((opt (Option (Result i64 str)))) -> (i64 (>= result 0))\n" + "  (match opt\n" + "    (None 0)\n" + "    ((Some (Ok n)) :when (and (> n 10) (< n 1000000)) (* n 2))\n" + "    ((Some (Ok n)) :when (> n 0) n)\n" + "    ((Some (Ok _)) 0)\n" + "    ((Some (Err _msg)) 0)))\n" + "(def nested-res ((flag bool) (x i64)) -> (Option (Result i64 str))\n" + "  (if flag (Some (Ok x)) (None)))\n" + "(def when-fallthrough ((x i64)) -> (i64 (>= result 0))\n" + "  (match x (v :when (and (> v 10) (< v 1000000)) (* v 2)) (v :when (> v 0) v) (_ 0)))\n" + "(def when-or-test ((x i64)) -> (i64 (>= result 1))\n" + "  (match x ((or 1 2) :when (> x 0) (+ x 10)) (_ 1)))\n" + "(def caller-bumped ((n i64 (and (> n 0) (< n 999999999)))) -> (i64 (>= result 2)) (bumped n))\n" + "(struct Point (x i64) (y i64))\n" + "(def pt-pos ((x i64 (> x 0))) -> (Point (> (Point-x result) 0)) (make-Point x 0))\n" + "(def raw-i64-ok () -> Point (make-Point (+ 1152921504606846975 10) 0))\n" + "(def req-only ((x i64 (> x 0))) -> i64 x)\n" + "(def list-ne ((xs list)) -> (list (not (null result))) (requires (not (null xs))) xs)\n" + "(def i32-safe-add-len ((a i32-vec) (b i32-vec)) -> i64\n" + "  (requires (= (i32-vec-len a) (i32-vec-len b)) (> (i32-vec-len a) 0))\n" + "  (ensures (= result (i32-vec-len a)))\n" + "  (i32-vec-len (i32-vec-add a b)))\n" + "(def u8-safe-find ((v u8-vec) (s i64)) -> i64\n" + "  (requires (and (>= s 0) (<= s (u8-vec-len v))))\n" + "  (ensures (and (>= result -1) (< result (u8-vec-len v))))\n" + "  (u8-vec-find v 65 s))\n" + "(def f32-safe-add-len ((a f32-vec) (b f32-vec) (k f64)) -> i64\n" + "  (requires (= (f32-vec-len a) (f32-vec-len b)))\n" + "  (ensures (= result (f32-vec-len a)))\n" + "  (f32-vec-len (f32-vec-scale (f32-vec-add a b) k)))\n" + "(def req-pos ((x i64)) -> i64 (requires (and (> x 0) (< x 1000000000))) (ensures (>= result 2)) (+ x 1))\n" + "(def use-req-let ((a i64) (b i64)) -> i64\n" + "  (requires (and (> a 0) (< a 1000000000) (> b 0) (< b 1000000000))) (ensures (>= result 4))\n" + "  (let ((p (req-pos a)) (q (req-pos b))) (+ p q)))\n" + "(def use-req-contract ((a i64)) -> i64\n" + "  (ensures (= result (if (and (> a 0) (< a 1000000000)) (req-pos a) 1)))\n" + "  (if (and (> a 0) (< a 1000000000)) (req-pos a) 1))\n" + "(def res-inc ((result i64)) -> i64 (requires (and (>= result 0) (< result 1000000000))) (ensures (>= result 1)) (+ result 1))\n" + "(def cond-else ((else bool)) -> i64 (ensures (= result (if else 1 0))) (cond (else 1) (t 0)))\n" + "(def string-identity ((s str)) -> str (ensures (equal result s)) s)\n" + "(def hy-local ((x-y i64)) -> i64 (ensures (equal result x-y)) (let ((x_y 16)) x-y))\n" + "(def hy-contract ((a-b i64)) -> i64 (ensures (let ((a_b 16)) (= result a-b))) a-b)\n" + "(def match-or ((x i64)) -> i64 (ensures (or (= result 10) (= result 0))) (match x ((or 1 2) 10) (_ 0)))\n" + "(def mb ((x i64)) -> i64 (ensures (>= result 0)) (match (< x 1) (nil 0) (t 1)))\n" + "(def bool-truthy-ok ((b bool)) -> i64 (ensures (or (= result 0) (= result 1))) (if b 1 0))\n" + "(def bool-ret-ok ((x i64)) -> bool (ensures (or (eq result t) (eq result nil))) (< x 1))\n");
  const r = xanVerifySource(src);
  return xanStReport("modules-generics-laws-parity", head(r), (
    al_truthy(head(r))
      ? (() => {
        const v = tail(r);
        return ("defuns=" + String(al_at(v, 0n)) + " specs=" + String(al_at(v, 1n)) + " laws=" + String(al_at(v, 2n)) + " vcs=" + String(al_at(v, 3n)) + " kernel_certs=" + String(al_at(v, 4n)));
      })()
      : tail(r)
  ));
}

/** Test 5: Pure Integer Gaps (CG cuts + Branch-and-Bound) & SAT Non-False-Pass */
/** @caps !io */
function xanStIntGaps() {
  const okSrc = ("(def odd-eq-even ((x i64)) -> i64\n" + "  (ensures (= result 0))\n" + "  (if (= (* 2 x) 1) (/ 1 0) 0))\n" + "(def diamond-gap ((x i64) (y i64)) -> i64\n" + "  (ensures (= result 0))\n" + "  (if (and (= (+ x y) 1) (= (- x y) 0)) 999 0))\n" + "(def squeeze-int ((x i64)) -> i64\n" + "  (requires (and (>= (* 2 x) 3) (<= (* 2 x) 4)))\n" + "  (ensures (= result 2))\n" + "  x)\n");
  const badSat = [
    "(def sat-bad ((x i64) (y i64)) -> i64 (requires (and (= (+ (* 2 x) (* 3 y)) 5) (>= x 1) (>= y 1))) (ensures (= result 999)) 0)",
    "(def false-clamp ((x i64) (lo i64) (hi i64)) -> i64 (ensures (and (>= result lo) (<= result hi))) (if (< x lo) lo (if (> x hi) hi x)))",
    "(def false-law-test ((x i64)) -> i64 x) (law bad-add (x) (+ x 1) (+ x 2))",
    "(law bad-dist (a b c) (* a (+ b c)) (+ (* a b) c))",
    "(def vacuous-req ((x i64)) -> i64 (requires (and (> x 0) (< x 0))) (ensures (= result 999)) (/ 1 0))",
    "(def vacuous-gap ((x i64)) -> i64 (requires (= (* 2 x) 1)) (ensures (= result 999)) 0)"
  ];
  const r1 = xanVerifySource(okSrc);
  const r2 = xanStAllRejected(badSat, 0n);
  const pass = (al_truthy(head(r1)) ? head(r2) : null);
  return xanStReport("integer-cg-bnb-and-sat", pass, (al_truthy(pass) ? ("int_gap_specs=" + String(al_at(tail(r1), 1n)) + " sat_rejected=" + String(tail(r2))) : ((head(r1) === null) ? tail(r1) : tail(r2))));
}

/** Test 6: Hardening Fail-Closed Suite (60+ adversarial rejection cases matching xa_lean) */
/** @caps !io */
function xanStHardening() {
  const rejectSrcs = [
    "(defun bad-ens (x) (ensures (= result x)) x)",
    "(def bad ((x i64)) -> i64 (ensures (= result -1)) (car (cons x 0)))",
    "(def bad-req ((x i64)) -> i64 (requires (> x 0)) (car (cons x 0)))",
    "(def bad-req-untyped (x) (requires (> x 0)) x)",
    "(def div0 ((x i64)) -> i64 (ensures (= result 0)) (/ x 0))",
    "(def mod0 ((x i64)) -> i64 (mod x 0))",
    "(def fxdiv0 ((x i64)) -> i64 (fx/ x 0))",
    "(def div-unguarded ((x i64) (y i64)) -> i64 (ensures (= result 0)) (/ x y))",
    "(def div-shadow ((x i64) (y i64)) -> i64 (requires (not (= y 0))) (ensures (= result 0)) (let ((y 0)) (/ x y)))",
    "(def bad-rec ((n i64)) -> i64 (ensures (>= result 0)) (if (<= n 0) 0 (bad-rec (- n 1))))",
    "(def bad-compare ((s str)) -> str (ensures (= result s)) s)",
    "(def bad-order ((s str)) -> str (requires (<= s s)) s)",
    "(def bad-measure ((s str)) -> str (decreases s) s)",
    "(data bad-data (cons (a i64) (b i64)))",
    "(def bad-truth (t) t)",
    "(def bad-default () (cond (else 0)))",
    "(def + ((x i64) (y i64)) -> i64 x)",
    "(def local-call (+ x) (+ x 1))",
    "(def local-let (x) (let ((+ x)) (+ x 1)))",
    "(def local-let-star (x) (let* ((+ x) (y (+ x 1))) y))",
    "(def local-match (x) (match x ((cons + y) (+ y 1)) (_ 0)))",
    "(def bad-int-t ((x i64)) -> i64 (ensures (= result 1)) (match x (0 1) (t 2)))",
    "(defun match-dup (e) (match e ((cons x x) x) (_ 0)))",
    "(def eq-big () -> bool (ensures result) (eq (+ 1152921504606846975 1) (+ 1152921504606846975 1)))",
    "(def eq-heap () (let ((p (cons 1 2))) (eq p p)))",
    "(def fx-big () -> i64 (ensures (< result 0)) (fx+ (+ 1152921504606846975 1) 0))",
    "(def fx-big-lit () -> i64 (ensures (< result 0)) (fx+ 1152921504606846976 0))",
    "(def fx-overflow ((x i64)) -> i64 (requires (= x 1152921504606846975)) (ensures (> result 0)) (fx+ x 1))",
    "(def bad-iv-set ((v i64-vec) (i i64) (x i64)) -> i64 (ensures (= result (i64-vec-len v))) (i64-vec-len (i64-vec-set v i x)))",
    "(def bad-iv-ref () -> i64 (ensures (= result 0)) (i64-vec-ref (i64-vec-make 2 7) 99))",
    "(def bad-iv-ref-u () (i64-vec-ref (i64-vec-make 2 7) 99))",
    "(def bad-iv-neg () -> i64 (ensures (= result 0)) (i64-vec-len (i64-vec-make -5 1)))",
    "(def bad-iv-big () -> i64 (ensures (= result 1)) (i64-vec-len (i64-vec-make 1 9223372036854775808)))",
    "(def bad-iv-ret ((v i64-vec)) -> i64 (requires (> (i64-vec-len v) 0)) (i64-vec-ref v 0))",
    "(def bad-iv-sum ((v i64-vec)) -> i64 (requires (= (i64-vec-len v) 1)) (i64-vec-sum v))",
    "(def bad-iv-cap ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result n)) (i64-vec-len (i64-vec-make n 7)))",
    "(def bad-iv-shadow ((v i64-vec) (i i64)) -> i64 (requires (and (>= i 0) (< i (i64-vec-len v)))) (let ((i 999)) (i64-vec-ref v i)))",
    "(def bad-i32-ref ((v i32-vec)) -> i64 (ensures (= result 0)) (i32-vec-ref v 999))",
    "(def bad-i32-set ((v i32-vec) (i i64) (x i64)) -> i64 (ensures (= result (i32-vec-len v))) (i32-vec-len (i32-vec-set v i x)))",
    "(def bad-i32-add ((a i32-vec) (b i32-vec)) -> i32-vec (i32-vec-add a b))",
    "(def bad-i32-dot ((a i32-vec) (b i32-vec)) -> i64 (i32-vec-dot a b))",
    "(def bad-u8-ref ((v u8-vec)) -> i64 (ensures (= result 0)) (u8-vec-ref v 0))",
    "(def bad-u8-find ((v u8-vec)) -> i64 (ensures (= result -1)) (u8-vec-find v 65 999))",
    "(def bad-u8-byte ((v u8-vec)) -> i64 (requires (> (u8-vec-len v) 0)) (u8-vec-find v 300 0))",
    "(def bad-f32-ref ((v f32-vec)) -> f64 (f32-vec-ref v 0))",
    "(def bad-f32-add ((a f32-vec) (b f32-vec)) -> f32-vec (f32-vec-add a b))",
    "(def bad-f32-dot ((a f32-vec) (b f32-vec)) -> f64 (f32-vec-dot a b))",
    "(def bad-f32-sum ((a f32-vec)) -> f64 (f32-vec-sum a))",
    "(def bad-f32-div0 (x y) (f32-vec-make 4 (/ x y)))",
    "(def bad-bool-eq-ret ((b bool)) -> bool (ensures (or (eq result t) (eq result nil))) b)",
    "(def bad-bool-eq-t ((b bool)) -> i64 (ensures (= result 1)) (if b (if (eq b t) 1 0) 1))",
    "(def bad-bool-eq-t2 ((b bool)) -> i64 (ensures (= result 1)) (if b (if (eq b t) 1 0) 1)) (def bad-bool-eq-g ((x bool)) -> i64 (bad-bool-eq-t2 x))",
    "(struct cfg (flag bool) (n i64)) (def bad-bool-field ((c cfg)) -> i64 (ensures (= result 1)) (if (cfg-flag c) (if (eq (cfg-flag c) t) 1 0) 1))",
    "(data (Opt a) (Non) (Som (val a))) (def bad-bool-payload ((o (Opt bool))) -> i64 (ensures (= result 1)) (match o ((Non) 1) ((Som b) (if b (if (eq b t) 1 0) 1))))",
    "(def bad-bool-match ((b bool)) -> i64 (ensures (>= result 0)) (match b (nil 0) (t 1)))",
    "(def bad-bool-and-val ((a bool) (b bool)) -> bool (ensures (or (eq result t) (eq result nil))) (and a b))",
    "(def bad-bool-or-val ((a bool) (b bool)) -> bool (ensures (or (eq result t) (eq result nil))) (or a b))",
    "(def bad-guard-bool ((b bool) (x i64)) -> i64 (ensures (= result 0)) (match b (nil 0) (t :when (> x 0) 0)))",
    "(def bad-guard-bool-u (b) (match b (nil 0) (t :when (> 1 0) 1)))",
    "(data Opt2 (None2) (Some2 (v i64))) (def bad-guard-adt ((o Opt2)) -> i64 (match o (None2 0) ((Some2 n) :when (> n 0) n)))",
    "(def bad-bool-inc ((b bool)) -> i64 (match b (nil 0)))",
    "(def bad-parlet1 ((v i32-vec) (w i32-vec)) -> i64 (requires (> (i32-vec-len v) 0)) (let ((v w) (m (i32-vec-len v))) (i32-vec-ref v 0)))",
    "(def bad-parlet2 ((v i32-vec) (w i32-vec)) -> i64 (let ((m (i32-vec-len v)) (v w)) (if (< 0 m) (i32-vec-ref v 0) 0)))",
    "(def bad-parlet-alias ((v i32-vec)) -> i64 (let ((v (i32-vec-make 5 0)) (a v)) (i32-vec-ref a 0)))",
    "(data Opt3 (None3) (Some3 (v i64))) (def bad-or-t ((x Opt3)) -> i64 (match x ((or None3 t) 1)))",
    "(data Opt4 (None4) (Some4 (v i64))) (def bad-or-else ((x Opt4)) -> i64 (match x ((or None4 else) 1)))",
    "(data (NOpt a) (NNone) (NSome (v a))) (data (NRes o e) (NOk (v o)) (NErr (m e))) (def bad-nested-adt ((x (NOpt (NRes i64 str)))) -> i64 (match x (NNone 0) ((NSome (NOk n)) n)))",
    "(def bad-io-caller ((x i64)) -> i64 (eff x)) (def eff ((x i64)) -> i64 !io (print x) x)",
    "(def bad-io-ens ((x i64)) -> i64 !io (ensures (> result 0)) 1)",
    "(def bad-pure ((x i64)) -> i64 !pure x)",
    "(def bad-cap ((x i64)) -> i64 !bogus x)",
    "(def bad-bang-ty ((x !i64)) -> i64 x)",
    "(def bad-unknown-ty ((x BogusTy)) -> i64 0)",
    "(def bad-dup-let ((x i64)) -> i64 (let ((a 1) (a 2)) a))",
    "(def bad-dup-parlet ((x i64)) -> i64 (par-let ((a 1) (a 2)) a))",
    "(def bad-bare-special () if)",
    "(def eff (x) !io (print x)) (def leak-fn () eff)",
    "(def leak-bi () sys-exec)",
    "(def eff (x) !io (print x)) (def leak-par () (let ((eff 1) (y eff)) y))",
    "(def bad-u8-val ((v !u8-vec)) -> !u8-vec (requires (> (u8-vec-len v) 0)) (u8-vec-set v 0 256))",
    "(struct CycA (b CycB)) (struct CycB (a CycA))",
    "(module ../evil (defun f (x) x))",
    "(module a (export ghost) (defun x () 1))",
    "(module a (import a) (defun x () 1))",
    "(module a (import b) (defun f () 1)) (module b (import a) (defun g () 1))",
    "(module a (export x) (defun x () 1)) (module b (export x) (defun x () 2)) (module c (import a) (import b) (defun y () (x)))",
    "(module a (export f) (defun f () 1) (defun priv () 2)) (def g () (a/priv))",
    "(module a (export f) (defun f () 1)) (def g () (a/f))",
    "(def flt-eq ((x f64)) -> bool (ensures result) (equal x x))",
    "(def flt-disj () -> i64 (ensures (= result 0)) (if (equal 1.0 1.00) 999 0))",
    "(def flt-neg0 () -> i64 (ensures (= result 0)) (if (equal -0.0 0.0) 999 0))",
    "(struct FBox (x f64)) (def fbox-eq ((b FBox)) -> bool (ensures result) (equal b b))",
    "(def f32-round () -> i64 (ensures (= result 0)) (if (equal (f32-vec-ref (f32-vec-set (f32-vec-make 1 0.0) 0 16777216) 0) (f32-vec-ref (f32-vec-set (f32-vec-make 1 0.0) 0 16777217) 0)) 0 1))",
    "(def f32-bridge ((x i64)) -> i64 (requires (= x 16777217)) (ensures (= result 0)) (let ((v (f32-vec-set (f32-vec-make 1 0.0) 0 x))) (if (equal (f32-vec-ref v 0) 16777217.0) 0 1)))",
    "(def helper ((x i64)) -> i64 (ensures (= result 42)) 42) (def evil ((helper i64)) -> i64 (ensures (= result 42)) (helper 0))",
    "(def helper ((x i64)) -> i64 (+ x 1)) (law bad-shadow (helper) (helper 0) 1)",
    "(def sdiv ((x i64) (y i64)) -> i64 (requires (not (= y 0))) (/ x y)) (def evil-div () (sdiv 10 0))",
    "(def need-b ((b bool)) -> i64 (ensures (or (= result 1) (= result 2))) (match b (nil 1) (t 2))) (def evil-b () (need-b 42))",
    "(data NatT (ZT) (ST (n NatT))) (def bad-nt ((x NatT)) -> i64 (match x ((ST t) 1) (ZT 0)))",
    "(def need-il ((xs (list i64))) -> i64 (len xs)) (def pass-raw ((xs list)) -> i64 (need-il xs))",
    "(def trick-shadow (x) (let ((v (i64-vec-make 5 0))) (match x (v (i64-vec-ref v 0)))))",
    "(def trick-kind () (let ((v (u8-vec-make 5 0))) (i64-vec-ref v 0)))",
    "(def trick-fx (x) (fx* x x))",
    "(def trick-f64v () (f64-vec-axpy nil nil nil))",
    "(def trick-bind (x) (let ((v (i64-vec-make 5 0))) (bind (v) (values x) (i64-vec-ref v 0))))",
    "(def bad-vlen-arity ((v i64-vec)) -> i64 (i64-vec-len v 1))",
    "(def evil-nan ((fv f32-vec) (xs (list i64))) -> i64 (requires (> (len fv) 0)) (ensures (= result 0)) (let ((l1 (cons (f32-vec-ref fv 0) xs)) (l2 (cons (f32-vec-ref fv 0) xs))) (if (equal l1 l2) 0 1)))",
    "(def pass-raw-cons ((xs list)) -> (list i64) (cons 1 xs))",
    "(def evil-length ((v i64-vec)) -> i64 (requires (= (len v) 5)) (ensures (= result 5)) (length v))",
    "(def evil-len-oob ((v i64-vec)) -> i64 (requires (= (len v) 5)) (i64-vec-ref v (- 9 (length v))))",
    "(module a__b (export Opt None Some) (data Opt (None) (Some (v i64)))) (import a__b) (def evil ((x Opt)) -> i64 (ensures (= result 999)) (match x (None 999) ((Some v) 0)))",
    "(struct PointC (x i64)) (def PointC-x ((p PointC)) -> i64 (ensures (= result 999)) 999) (def evil () -> i64 (ensures (= result 0)) (PointC-x (make-PointC 0)))",
    "(struct PointU (x i64)) (def PointU-with-x ((p PointU) (v i64)) -> PointU (make-PointU 999)) (def evil () -> i64 (ensures (= result 5)) (PointU-x (PointU-with-x (make-PointU 0) 5)))",
    "(struct PointM (x i64)) (def make-PointM ((x i64)) -> i64 999) (def evil () -> i64 (ensures (= result 0)) (PointM-x (make-PointM 0)))",
    "(data OptC (NoneC) (SomeC (v i64))) (def SomeC ((x i64)) -> i64 (ensures (= result 999)) 999) (def evil () -> i64 (ensures (= result 5)) (match (SomeC 5) (NoneC 0) ((SomeC v) v)))",
    "(def bad-at () (at (u8-vec-make 2 7) 99))",
    "(def bad-put () (put (u8-vec-make 2 7) 0 999))",
    "(def bad-vref () (vec-ref (vec 1) 99))",
    "(law bad-trailing (x) (+ x 0) x extra)",
    "(module m (verify-theorem bad-trailing (x) (+ x 0) x extra))",
    "(module m (bidi-law bad-tail () 1 1 . extra))",
    "(module m (law nil () 1 1))",
    "(verify-theorem t () 1 1)",
    "(module m (verify-theorem bad-nil-var (nil) 1 1))",
    "(bidi-law bad-t-var (t) 1 1)",
    "(law duplicate () 1 1) (verify-theorem duplicate () 2 2)",
    "(module m (verify-theorem duplicate () 1 1) (bidi-law duplicate () 2 2))",
    "(module m (def + ((a i64) (b i64)) -> i64 0) (def f ((x i64)) -> i64 (ensures (= result (+ x 1))) (+ x 1)))",
    "(module m (export +) (def + ((a i64) (b i64)) -> i64 0)) (import m) (def f () -> i64 (+ 1 2))",
    "(module m (def - ((a i64) (b i64)) -> i64 0) (def f () -> i64 (- 5 1)))",
    "(module m (def = ((a i64) (b i64)) -> bool t) (def f () -> bool (= 1 2)))",
    "(module m (struct + (x i64)) (def f () -> i64 0))",
    "(module m (data D (+ (x i64))) (def f () -> i64 0))",
    "(def ovf-ret () -> i64 (ensures (> result 0)) (+ 1152921504606846975 1))",
    "(def ovf-abs ((x i64)) -> i64 (ensures (>= result 0)) (if (< x 0) (- 0 x) x))",
    "(def id64 ((x i64)) -> i64 x) (def ovf-arg () -> i64 (id64 (+ 1152921504606846975 1)))",
    "(data OBox (OB (v i64))) (def ovf-adt () -> OBox (OB (+ 1152921504606846975 1)))",
    "(struct RawS (a i64) (b i64)) (def ovf-raw64 () -> RawS (make-RawS (+ 9223372036854775807 1) 0))",
    "(struct RawS2 (a i64) (b i64)) (def ovf-raw-read ((p RawS2)) -> i64 (RawS2-a p))",
    "(struct (GBox a) (v a)) (def ovf-gbox () -> (GBox i64) (make-GBox (+ 1152921504606846975 1)))",
    "(def ovf-vsum ((v i64-vec)) -> i64 (i64-vec-sum v))",
    "(def ovf-idot ((a i32-vec) (b i32-vec)) -> i64 (requires (= (i32-vec-len a) (i32-vec-len b))) (i32-vec-dot a b))",
    "(def bad-fxshl-k ((x i64)) -> i64 (requires (= x 0)) (fxshl x 61))",
    "(def bad-fxshl-ovf ((x i64)) -> i64 (fxshl x 1))",
    "(data NOpt (NNone) (NSome (v i64))) (def bare-none () -> NOpt NNone)",
    "(data NOptU (NNoneU) (NSomeU (v i64))) (def bare-none-u () NNoneU)",
    "(module m (export D x__y z) (data D (x__y (v i64)) (z))) (import m) (def bad-du ((d D)) -> i64 (ensures (= result 999)) (match d ((x__y v) 0) (z 999)))",
    "(struct UPt (x i64)) (def bad-u-pt () (UPt-x 42))",
    "(data UOpt (UNone) (USome (v i64))) (def bad-u-adt () (USome-v 42))",
    "(def bad-u-get (x) (get x 'a))",
    "(def bad-u-mput (x) (map-put x 'a 1))",
    "(def bad-u-car (x) (car x))",
    "(def bad-u-cdr (x) (cdr x))",
    "(def bad-u-bind (x) (bind (a b) x a))",
    "(def bad-u-bind-arity () (bind (a b) (values 1) a))",
    "(def bad-u-match (x) (match x (0 1)))",
    "(def bad-u-arith (x) (+ x 1))",
    "(def bad-u-rec (x) (bad-u-rec x))",
    "(def bad-u-mut1 (x) (bad-u-mut2 x)) (def bad-u-mut2 (x) (bad-u-mut1 x))",
    "(def bad-pt ((x i64) y) (+ x 1))",
    "(def bad-pt2 (x) -> i64 x)",
    "(def bad-var-cmp ((x i64)) -> bool (< 1 x 10))",
    "(def bad-var-eq ((x i64) (y i64)) -> bool (= 1 x y))",
    "(def bad-f32-scale-int ((v f32-vec)) -> f32-vec (f32-vec-scale v 2))",
    "(def bad-f32-scale-int-u () (f32-vec-scale (f32-vec-make 2 0) 2))",
    "(def bad-float-lit () -> f64 1.5)",
    "(def bad-float-lit-u () 1.5)",
    "(def bad-case-dup ((x i64)) -> i64 (case x (t 1) (else 2)))",
    "(def bad-case-dup-u (x) (case x (else 1) (t 2)))",
    "(def f64 ((s str)) -> i64 (len s)) (def caller () (f64 42))",
    "(def intp ((x i64)) -> i64 (requires (> x 0)) (/ 10 x)) (def caller () (intp 0))",
    "(def f64 ((s str)) -> i64 (len s)) (def caller () (f32-vec-scale (f32-vec-make 1 0) (f64 2)))",
    "(module a (export none) (def none ((x i64)) -> i64 x)) (module b (export opt some none) (data opt (some (v i64)) none)) (import a) (import b) (def f ((x opt)) -> i64 (match x (none 0)))",
    "(def bad-u-makemap () (make-map 'a 1))",
    "(def bad-th-empty () -> i64 (->>))",
    "(def bad-th-let () -> i64 (->> 1 (let ((x 2)) x)))",
    "(def bad-th-and () -> bool (->> t (and t)))",
    "(def bad-th-lit () -> i64 (->> 1 42))",
    "(def bad-th-nil-hd () -> i64 (->> 1 (nil 2)))",
    "(def bad-th-t-hd () -> i64 (->> 1 (t 2)))",
    "(def bad-th-nil () -> i64 (->> 1 nil))",
    "(def bad-th-t () -> i64 (->> 1 t))",
    "(def ->> ((x i64)) -> i64 x)",
    "(module m (def ->> ((x i64)) -> i64 x))",
    "(def bad-bare-th () ->>)",
    "(def bad-sh-th-let ((x i64)) -> i64 (let ((->> 1)) (->> x (+ 1))))",
    "(def bad-sh-th-param ((->> i64)) -> i64 (->> 1 (+ 2)))",
    "(def bad-sh-th-lets ((x i64)) -> i64 (let* ((->> 1) (y (->> x (+ 1)))) y))",
    "(def bad-sh-th-match ((x i64)) -> i64 (match x (->> (->> x (+ 1)))))",
    "(def bad-th-ovf () -> i64 (ensures (> result 0)) (->> 1152921504606846975 (+ 1)))",
    "(def bad-th-imp ((x i64)) -> i64 (->> x (+ 1) . 2))",
    "(module m (export f) (def f 123 456))",
    "(module m (export f) (def f () 1)) (def g 123 456)",
    "(module m (export f) (def f () 1)) (def g ((x i64) . 1) 0)",
    "(module m (export f) (def f () 1)) (struct)",
    "(module m (export f) (def f () 1)) (data)",
    "(def bad-vec-len () -> i64 (ensures (= result 3)) (len #(1 2)))",
    "(def bad-vec-eq () -> bool (equal #(1 2) #(1 2)))",
    "(def bad-vec-type () -> i64-vec #(1 2))",
    "(def proc-wait ((x i64)) -> i64 x)",
    "(def proc-spawn ((x i64)) -> i64 x)"
  ];
  const r = xanStAllRejected(rejectSrcs, 0n);
  const okp = xanVerifySource(("(def proc-item ((x i64)) -> i64 (requires (and (>= x 0) (< x 1000))) (ensures (>= result 1)) (+ x 1))\n" + "(def use-proc-item ((x i64)) -> i64 (if (and (>= x 0) (< x 1000)) (proc-item x) 1))\n"));
  const pass = (al_truthy(head(r)) ? head(okp) : null);
  return xanStReport("hardening-fail-closed", pass, (al_truthy(pass) ? ("rejected=" + String(tail(r)) + "/" + String(xanProperListLen(rejectSrcs)) + " + pure proc-item accepted") : ((head(r) === null) ? tail(r) : ("pure user proc-item rejected: " + String(tail(okp))))));
}

/** Test 7: Kernel-Certified Optimizer Equivalence (--equiv-orig) */
/** @caps !io */
function xanStOptEquiv() {
  const ok1 = xanVerifyOptEquiv("(def mul2 ((x i64)) -> i64 (requires (and (>= x -1000) (<= x 1000))) (ensures (= result (* x 2))) (fx* x 2))", "(def mul2 ((x i64)) -> i64 (requires (and (>= x -1000) (<= x 1000))) (ensures (= result (* x 2))) (fxshl x 1))");
  const ok2 = xanVerifyOptEquiv("(def dist ((x i64) (y i64) (z i64)) -> i64 (requires (and (>= x -100) (<= x 100) (>= y -100) (<= y 100) (>= z -100) (<= z 100))) (fx+ (fx* x y) (fx* x z)))", "(def dist ((x i64) (y i64) (z i64)) -> i64 (requires (and (>= x -100) (<= x 100) (>= y -100) (<= y 100) (>= z -100) (<= z 100))) (fx* x (fx+ y z)))");
  const ok3 = xanVerifyOptEquiv("(def sum-to ((n i64)) -> i64 (requires (and (>= n 0) (<= n 1000))) (decreases n) (ensures (and (>= result 0) (<= result (* n 1000)))) (if (= n 0) 0 (+ (+ n 0) (sum-to (- n 1)))))", "(def sum-to ((n i64)) -> i64 (requires (and (>= n 0) (<= n 1000))) (decreases n) (ensures (and (>= result 0) (<= result (* n 1000)))) (if (= n 0) 0 (+ n (sum-to (- n 1)))))");
  const ok4 = xanVerifyOptEquiv("(def h ((x i64)) -> i64 (requires (< x 1000)) (+ x 1)) (def f ((x i64)) -> i64 (requires (< x 1000)) (h (+ x 0)))", "(def h ((x i64)) -> i64 (requires (< x 1000)) (+ x 1)) (def f ((x i64)) -> i64 (requires (< x 1000)) (h x))");
  const ok5 = xanVerifyOptEquiv("(def f ((x i64)) -> i64 (requires (and (>= x -100) (<= x 100))) (ensures (= result (+ (* 2 x) 2))) (->> x (+ 1) (* 2)))", "(def f ((x i64)) -> i64 (requires (and (>= x -100) (<= x 100))) (ensures (= result (+ (* 2 x) 2))) (+ (* 2 x) 2))");
  const bad1 = xanVerifyOptEquiv("(def mul2 ((x i64)) -> i64 (requires (and (>= x -1000) (<= x 1000))) (fx* x 2))", "(def mul2 ((x i64)) -> i64 (requires (and (>= x -1000) (<= x 1000))) (fxshl x 2))");
  const bad2 = xanVerifyOptEquiv("(def f ((x i64)) -> i64 (ensures (= result x)) x)", "(def f ((x i64)) -> i64 x)");
  const bad3 = xanVerifyOptEquiv("(def e ((x i64)) -> i64 !io (print x) x)", "(def e ((x i64)) -> i64 !io x)");
  const bad4 = xanVerifyOptEquiv("(def u (x) (if t x 0))", "(def u (x) x)");
  const bad5 = xanVerifyOptEquiv("(def f ((x i64)) -> i64 (fx* x 1))", "(def f ((x i64)) -> i64 (fxshl x 1))");
  const bad6 = xanVerifyOptEquiv("(def h ((x i64)) -> i64 (ensures (= result 1)) 2) (def f ((x i64)) -> i64 (h x))", "(def h ((x i64)) -> i64 (ensures (= result 1)) 2) (def f ((x i64)) -> i64 1)");
  const bad7 = xanVerifyOptEquiv("(def loop ((x i64)) -> i64 (loop x)) (def f ((x i64)) -> i64 (let ((dead (loop x))) 42))", "(def loop ((x i64)) -> i64 (loop x)) (def f ((x i64)) -> i64 42)");
  const bad8 = xanVerifyOptEquiv("(def f ((x i64)) -> i64 x) (law bogus (x) (+ x 1) (+ x 2))", "(def f ((x i64)) -> i64 x) (law bogus (x) (+ x 1) (+ x 2))");
  const ok = (
    al_truthy(head(ok1))
      ? (
        al_truthy(head(ok2))
          ? (
            al_truthy(head(ok3))
              ? (
                al_truthy(head(ok4))
                  ? (
                    al_truthy(head(ok5))
                      ? (
                        al_bool((head(bad1) === null)) &&
                        (
                          al_bool((head(bad2) === null)) &&
                          (
                            al_bool((head(bad3) === null)) &&
                            (
                              al_bool((head(bad4) === null)) &&
                              (
                                al_bool((head(bad5) === null)) &&
                                (
                                  al_bool((head(bad6) === null)) &&
                                  (al_bool((head(bad7) === null)) && al_bool((head(bad8) === null)))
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
  );
  return xanStReport("opt-equiv-kernel", ok, (al_truthy(ok) ? "valid=5/5 invalid_rejected=8/8" : ((head(ok1) === null) ? ("ok1 failed: " + tail(ok1)) : ((head(ok2) === null) ? ("ok2 failed: " + tail(ok2)) : ((head(ok3) === null) ? ("ok3 failed: " + tail(ok3)) : ((head(ok4) === null) ? ("ok4 failed: " + tail(ok4)) : ((head(ok5) === null) ? ("ok5 failed: " + tail(ok5)) : "an invalid equivalence was unexpectedly accepted")))))));
}

/** Test 7: the verifier reads source exactly like the compiler (builtin parse-lisp): |...| symbols, bare-dot pairs, f64 literals. */
/** @caps !try */
function xanStReaderAgree(src) {
  const mine = xanParseLisp(src);
  const ref = xaTry(
    (() => {
      return parseLisp(src);
    })
  );
  if (al_eq(al_at(ref, 0n), sym("ok"))) {
    return (al_truthy(head(mine)) ? al_equal(tail(mine), al_at(ref, 1n)) : null);
  } else {
    return al_bool((head(mine) === null));
  }
}

/** Self-test verifying exact reader parity with builtin parse-lisp, |...| symbol support, and f64 fail-closed rejection. */
/** @caps (!io !try) */
function xanStReader() {
  const snips = [
    "(def f (x) (+ x 1))",
    "(a |b c| d) |;| |\"| |)| |(| 1 -2 a.b 1. .5 +5",
    "(a . b) (a |.| b) (a . b c) (. a) '. '(x . y) #(. 1) #(|y| 2)",
    "'|x| ''q (quote |nil|) |nil| nil",
    "\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)",
    "(def |a;b| (x) x) ; c",
    "(a",
    "\"abc",
    "(a |b)",
    ")",
    "#(a . b)",
    "'",
    "(a '(",
    "|",
    "|a\\"
  ];
  const agree = xanStAllAgree(snips, 0n);
  const f64Rej = (
    (!(al_truthy(head(xanParseLisp("(def f () 1.5)")))))
      ? (
        (!(al_truthy(head(xanParseLisp("(def f () '(2e3))")))))
          ? head(xanParseLisp("(def f () '|1.5|)"))
          : null
      )
      : null
  );
  const barOk = xanStAllRejectedNot([
    "(def |my fn| ((x i64)) -> i64 (ensures (>= result x)) (+ x 0))",
    "(def g () -> i64 (ensures (= result 1)) (let ((|a;b| 1)) |a;b|))",
    "(def h ((x i64)) -> i64 (requires (< x 1000)) (ensures (= result (+ x 1))) (let ((|x y| (+ x 1))) |x y|))",
    "(def v1 () #(1 2))",
    "(def v2 () #(print 1))"
  ], 0n);
  const barBad = xanStAllRejected([
    "(def |a b| ((x i64)) -> i64 (ensures (> result x)) x)",
    "(def g () -> i64 (ensures (= result 2)) (let ((|a;b| 1)) |a;b|))",
    "(def h ((x i64)) -> i64 (requires (< x 1000)) (ensures (= result 0)) (let ((|x y| (+ x 1))) |x y|))",
    "(def bad-case (x) (case x ((1 . 2) 1) (else 0)))"
  ], 0n);
  const ok = (
    al_truthy(head(agree))
      ? (al_truthy(f64Rej) ? (al_truthy(head(barOk)) ? head(barBad) : null) : null)
      : null
  );
  return xanStReport("reader-agrees-with-parse-lisp", ok, (
    al_truthy(ok)
      ? "private reader removed: |...| tokens, bare-dot pairs, #(. 1), errors agree with parse-lisp; f64 literals fail closed"
      : ("snippets=" + (al_truthy(head(agree)) ? "ok" : tail(agree)) + " f64=" + (al_truthy(f64Rej) ? "ok" : "BAD") + " bar-ok=" + (al_truthy(head(barOk)) ? "ok" : tail(barOk)) + " bar-bad=" + (al_truthy(head(barBad)) ? "ok" : tail(barBad)))
  ));
}

/** Check reader agreement with builtin parse-lisp across every snippet in the edge-case corpus. */
/** @caps !try */
function xanStAllAgree(srcs, idx) {
  if ((srcs === null)) {
    return cons(true, idx);
  } else if (al_truthy(xanStReaderAgree(head(srcs)))) {
    return xanStAllAgree(tail(srcs), al_wrap((idx + 1n)));
  } else {
    return cons(null, ("snippet #" + String(idx) + " disagrees with parse-lisp: " + head(srcs)));
  }
}

/** Assert that every positive source program in a list passes xan-verify-source. */
/** @param {XanStrList} srcs @param {bigint} idx @returns {XanResPair} */
function xanStAllRejectedNot(srcs, idx) {
  if ((srcs === null)) {
    return cons(true, idx);
  } else {
    const r = xanVerifySource(head(srcs));
    if (al_truthy(head(r))) {
      return xanStAllRejectedNot(tail(srcs), al_wrap((idx + 1n)));
    } else {
      return cons(
        null,
        ("case #" + String(idx) + " unexpectedly FAILED (" + String(tail(r)) + "): " + head(srcs))
      );
    }
  }
}

/** Verify hygienic short-circuiting `or` lowering when user parameters collide with `__xan_or`. */
/** @caps !io */
function xanStR5OrHygiene() {
  const okSrc = ("(def hygiene-or-false ((__xan_or bool)) -> i64\n" + "  (requires (not __xan_or))\n" + "  (ensures (= result 0))\n" + "  (let ((r (or nil __xan_or))) (if r 1 0)))\n" + "(def hygiene-or-true ((__xan_or bool)) -> i64\n" + "  (requires __xan_or)\n" + "  (ensures (= result 1))\n" + "  (let ((r (or nil __xan_or))) (if r 1 0)))\n" + "(def hygiene-or-3 ((__xan_or bool) (b bool)) -> i64\n" + "  (requires __xan_or)\n" + "  (ensures (= result 1))\n" + "  (let ((r (or nil b __xan_or))) (if r 1 0)))\n");
  const okR = xanVerifySource(okSrc);
  const badSrcs = [
    "(def capture-or ((__xan_or bool)) -> i64 (ensures (= result 0)) (let ((r (or nil __xan_or))) (if r 1 0)))",
    "(def oob-via-or ((__xan_or bool)) -> i64 (let ((v (i64-vec-make 1 42)) (r (or nil __xan_or))) (if r (i64-vec-ref v 99) 0)))",
    "(def capture-or-nested ((__xan_or bool)) -> i64 (ensures (= result 0)) (let ((r (or nil (or nil __xan_or)))) (if r 1 0)))",
    "(def bad-thread-dm ((x i64)) -> i64 (->> x (defmacro a)))"
  ];
  const badR = xanStAllRejected(badSrcs, 0n);
  const ok = (al_truthy(head(okR)) ? head(badR) : null);
  return xanStReport("r5-or-hygiene-fail-closed", ok, (al_truthy(ok) ? "R5-4 hygienic value-position or: capture-or & oob-via-or fail closed, valid __xan_or specs pass" : ((head(okR) === null) ? ("valid hygiene-or failed: " + tail(okR)) : tail(badR))));
}

/** Test 11: Wave 2 type aliases, polymorphic defs, parameterized/unique containers, and 6 safe stdlib helpers. */
/** @caps !io */
function xanStW2AliasesPolyContainers() {
  const okSrc = ("(type PosInt i64)\n" + "(type (BoxVec a) (vec a))\n" + "(type ChainA ChainB)\n" + "(type ChainB ChainC)\n" + "(type ChainC i64)\n" + "(type (PairOf a) (pair a a))\n" + "(type (Unary a) (fn (a) a))\n" + "(type Age PosInt)\n" + "(struct Person (name str) (age Age))\n" + "(data (Maybe a) (Nothing) (Just (v a)))\n" + "(type MaybeInt (Maybe i64))\n" + "(type a i64)\n" + "(type (WrapA a) (vec a))\n" + "(def inc ((x PosInt (and (> x 0) (< x 1000000)))) -> (PosInt (> result 1)) (+ x 1))\n" + "(def use-chain ((x ChainA (and (> x 0) (< x 100)))) -> (ChainA (> result 1)) (+ x 1))\n" + "(def bv-len ((v (BoxVec i64))) -> (i64 (>= result 0)) (len v))\n" + "(def person-age-id ((p Person)) -> Age (Person-age p))\n" + "(def maybe-or ((m MaybeInt)) -> i64 (match m (Nothing 0) ((Just n) n)))\n" + "(def pair-id ((p (PairOf i64))) -> (PairOf i64) p)\n" + "(def fn-id ((f (Unary i64))) -> (fn (i64) i64) f)\n" + "(def fn0-id ((f (fn () i64))) -> (fn () i64) f)\n" + "(def pv-id ((pv (pvec i64))) -> (pvec i64) pv)\n" + "(def uv-len ((v (!vec i64))) -> (i64 (>= result 0)) (len v))\n" + "(def um-id ((m (!map str i64))) -> (!map str i64) m)\n" + "(def (id a) ((x a)) -> a x)\n" + "(def (swap-first a b) ((x a) (y b)) -> a x)\n" + "(def (inc-with a) ((x i64 (and (> x 0) (< x 1000))) (tag a)) -> (i64 (> result 1)) (+ x 1))\n" + "(def (poly-wrap a) ((v (WrapA a))) -> (vec a) v)\n" + "(def call-poly ((n i64 (and (> n 0) (< n 100)))) -> (i64 (= result (+ n 1))) (+ (id n) 1))\n" + "(def call-swap ((n i64 (and (> n 0) (< n 100))) (s str)) -> (i64 (= result n)) (swap-first n s))\n" + "(def s-mget ((m (map str i64)) (k str)) -> i64 (map-get-or m k 0))\n" + "(def s-get ((m (!map str i64)) (k str)) -> i64 (get-or m k 0))\n" + "(def s-vget ((v (vec i64)) (i i64)) -> i64 (vec-get-or v i 0))\n" + "(def s-pvget ((pv (pvec i64)) (i i64)) -> i64 (pvec-get-or pv i 0))\n" + "(def s-lhead ((xs (list i64))) -> i64 (list-head-or xs 0))\n" + "(def s-lhead-nil () -> (i64 (= result 42)) (list-head-or nil 42))\n" + "(def s-lhead-qnil () -> (i64 (= result 7)) (list-head-or '() 7))\n" + "(def s-parse ((s str)) -> vec (try-parse-lisp s))\n" + "(def (poly-vget a) ((v (vec a)) (i i64) (d a)) -> a (vec-get-or v i d))\n" + "(def (poly-lhead a) ((xs (list a)) (d a)) -> a (list-head-or xs d))\n" + "(module tal\n" + "  (export PosM BoxM inc-m pid-m)\n" + "  (type PosM i64)\n" + "  (type (BoxM a) (vec a))\n" + "  (def inc-m ((x PosM (and (> x 0) (< x 1000)))) -> (PosM (> result 1)) (+ x 1))\n" + "  (def (pid-m a) ((x a)) -> a x))\n" + "(import tal :as tm)\n" + "(def call-m ((x tm/PosM (and (> x 0) (< x 1000)))) -> (tm/PosM (> result 1)) (tm/inc-m x))\n" + "(def box-m-len ((v (tm/BoxM i64))) -> (i64 (>= result 0)) (len v))\n" + "(def call-pid-m ((n i64 (and (> n 0) (< n 100)))) -> (i64 (= result n)) (tm/pid-m n))\n" + "(struct NomA (lbl str) (x i64))\n" + "(type MyNomA NomA)\n" + "(def (ok-nom NomA) ((s MyNomA) (tag NomA)) -> i64 (NomA-x s))\n" + "(type FBar (|FN| (PosInt) PosInt))\n" + "(def use-fbar ((g FBar)) -> (fn (i64) i64) g)\n" + "(def (mk-empty a) ((n i64)) -> (list a) (requires (>= n 0)) (decreases n) (if (= n 0) '() (mk-empty (- n 1))))\n" + "(def get-f64-list () -> (list f64) (mk-empty 0))\n" + "(def get-i64-list () -> (list i64) (mk-empty 0))\n" + "(def use-poly-inst () -> i64 (ensures (>= result 0)) (let ((fa (get-f64-list)) (ib (get-i64-list))) (len ib)))\n" + "(def get-none-f64 () -> (Maybe f64) (Nothing))\n" + "(def get-none-i64 () -> (Maybe i64) (Nothing))\n" + "(def use-none-inst () -> i64 (ensures (= result 1)) (let ((fa (get-none-f64)) (ib (get-none-i64))) (match ib ((Nothing) 1) ((Just _) 1))))\n" + "(module m21 (export Pos21) (type Pos21 str))\n" + "(import m21)\n" + "(type Pos21 i64)\n" + "(def use-m21 ((x Pos21 (and (> x 0) (< x 100)))) -> (Pos21 (> result 1)) (+ x 1))\n" + "(module m22 (export Pos22) (type Pos22 i64) (def Pos22 ((x i64)) -> bool (> x 0)))\n" + "(import m22)\n" + "(def use-m22 ((x Pos22 (and (> x 0) (< x 100)))) -> (Pos22 (Pos22 result)) (+ x 1))\n");
  const okR = xanVerifySource(okSrc);
  const badSrcs = [
    "(type A A)",
    "(type A B) (type B A)",
    "(type (A x) (B x)) (type (B y) (A y))",
    "(type A (list A))",
    "(type A (fn (i64) A))",
    "(type (K x) i64) (type C (K C))",
    "(type (BoxVec a) (vec a)) (def f ((v BoxVec)) -> i64 0)",
    "(type (BoxVec a) (vec a)) (def f ((v (BoxVec i64 i64))) -> i64 0)",
    "(type PosInt i64) (def f ((x (PosInt i64))) -> i64 0)",
    "(type (Empty) i64)",
    "(type i64 str)",
    "(type type i64)",
    "(type !vec i64)",
    "(type (T i64) i64)",
    "(type (T a a) (pair a a))",
    "(type T i64) (struct T (x i64))",
    "(data D (Mk)) (type D i64)",
    "(type T i64) (type T str)",
    "(type NodeRef Node) (struct Node (next NodeRef))",
    "(type Age64 i64) (struct RawAge (age Age64)) (def bad-raw-alias ((r RawAge)) -> Age64 (RawAge-age r))",
    "(type UV (!vec i64)) (def f ((x (list UV))) -> i64 0)",
    "(def bad-bare-type () type)",
    "(def (f) ((x i64)) -> i64 x)",
    "(def (f a a) ((x a)) -> a x)",
    "(def (f i64) ((x i64)) -> i64 x)",
    "(def (f !io) ((x i64)) -> i64 x)",
    "(def (f m/a) ((x i64)) -> i64 x)",
    "(def (bad-swap a b) ((x a) (y b)) -> a y)",
    "(def (bad-add a) ((x a)) -> a (+ x 1))",
    "(def (bad-eq a) ((x a)) -> bool (ensures result) (equal x x))",
    "(def (bad-untyped a) (x) x)",
    "(def (same a) ((x a) (y a)) -> a x) (def bad ((n i64) (s str)) -> i64 (same n s))",
    "(def (id a) ((x a)) -> a x) (def bad ((s str)) -> i64 (id s))",
    "(def bad ((x (!pvec i64))) -> i64 0)",
    "(def bad ((x (!list i64))) -> i64 0)",
    "(def bad ((x (!pair i64 str))) -> i64 0)",
    "(def bad ((x (!i64-vec i64))) -> i64 0)",
    "(def bad ((x (!vec))) -> i64 0)",
    "(def bad ((x (!vec i64 i64))) -> i64 0)",
    "(def bad ((x (!map i64))) -> i64 0)",
    "(def bad ((x (!map str i64 bool))) -> i64 0)",
    "(def bad ((x (pvec))) -> i64 0)",
    "(def bad ((x (pvec i64 str))) -> i64 0)",
    "(def bad ((x (vec !vec))) -> i64 0)",
    "(def bad ((x (list (!vec i64)))) -> i64 0)",
    "(def bad ((x (fn ((!vec i64)) i64))) -> i64 0)",
    "(def bad ((x (fn (i64) (!vec i64)))) -> i64 0)",
    "(def bad-pv-len ((pv (pvec i64))) -> i64 (len pv))",
    "(def bad-pv-as-vec ((pv (pvec i64))) -> (vec i64) pv)",
    "(def bad ((m (map str i64)) (k str)) -> i64 (ensures (= result 0)) (map-get-or m k 0))",
    "(def bad ((v (vec i64)) (i i64)) -> i64 (ensures (>= result 0)) (vec-get-or v i 0))",
    "(def bad ((pv (pvec i64)) (i i64)) -> i64 (ensures (= result 0)) (pvec-get-or pv i 0))",
    "(def bad ((xs (list i64))) -> i64 (ensures (= result 0)) (list-head-or xs 0))",
    "(def bad ((s str)) -> vec (ensures (= (len result) 2)) (try-parse-lisp s))",
    "(def bad ((m (vec i64)) (k str)) -> i64 (map-get-or m k 0))",
    "(def bad ((v (pvec i64)) (i i64)) -> i64 (vec-get-or v i 0))",
    "(def bad ((pv (vec i64)) (i i64)) -> i64 (pvec-get-or pv i 0))",
    "(def bad ((x i64)) -> i64 (list-head-or x 0))",
    "(def bad ((n i64)) -> vec (try-parse-lisp n))",
    "(def bad ((m (map str i64)) (k str)) -> i64 (map-get-or m k (+ 1152921504606846975 1)))",
    "(def bad () -> i64 (list-head-or (cons (+ 1152921504606846975 1) nil) 0))",
    "(def bad (m k d) (map-get-or m k d))",
    "(def bad (s) (try-parse-lisp s))",
    "(struct a (x i64)) (type MyA a) (type (VecA a) (vec MyA)) (def crash ((v (VecA i64))) -> i64 (fx+ (vec-get-or v 0 0) 0))",
    "(struct a (x i64)) (type MyA a) (struct (Box a) (val MyA) (item a)) (def crash ((b (Box i64))) -> i64 (fx+ (Box-val b) 0))",
    "(struct a (x i64)) (type MyA a) (def (forge a) ((s MyA)) -> a s)",
    "(struct a (x i64)) (def bad-nom ((s (__xan_nom a))) -> i64 0)",
    "(struct S (x i64)) (type (A B) (struct B)) (type B (A S)) (def f ((x B)) -> i64 (S-x x))",
    "(struct S (x i64)) (struct T (y str)) (type (Hack S) (struct S)) (def bad ((x (Hack T))) -> str (T-y x))",
    "(struct S (x i64)) (struct T (y str)) (type (Hack2 S) (|STRUCT| S)) (def bad ((x (Hack2 T))) -> str (T-y x))",
    "(struct a (x i64)) (type (Id a) (|FN| (a) a)) (def f ((g (Id i64))) -> (fn (a) i64) g)",
    "(type |Foo| i64) (type foo str) (def f ((x foo)) -> str x)",
    "(def (mk-e a) ((n i64)) -> (list a) (requires (>= n 0)) (decreases n) (if (= n 0) '() (mk-e (- n 1)))) (def gf () -> (list f64) (mk-e 0)) (def gi () -> (list i64) (mk-e 0)) (def bad-m1 () -> i64 (let ((ib (gi)) (fa (gf))) (if (equal fa fa) 1 0)))",
    "(module m (export Pos) (type Pos i64)) (import m) (type Pos str) (def f ((x Pos)) -> i64 (+ x 1))",
    "(module m (export Pos) (type Pos i64) (def Pos ((x i64)) -> bool (> x 0))) (import m) (def bad ((x Pos)) -> (Pos (Pos result)) x)",
    "(def bad ((v (vec (list any)))) -> (vec (list any)) v)",
    "(def bad ((f (fn (any) i64))) -> (fn (any) i64) f)"
  ];
  const badR = xanStAllRejected(badSrcs, 0n);
  const ok = (al_truthy(head(okR)) ? head(badR) : null);
  return xanStReport("w2-aliases-poly-containers-stdlib", ok, (al_truthy(ok) ? (() => {
    const v = tail(okR);
    return ("defuns=" + String(al_at(v, 0n)) + " specs=" + String(al_at(v, 1n)) + " vcs=" + String(al_at(v, 3n)) + " rejected=" + String(tail(badR)) + "/" + String(xanProperListLen(badSrcs)));
  })() : ((head(okR) === null) ? ("positive suite failed: " + tail(okR)) : tail(badR))));
}

/**
 * Test 12: Opus types audit V-01..V-06/V-08/V-10 regressions -- each false pass must fail closed, while the
 * sound variants (validated-operand arithmetic, return/param guards, explicit-constructor matches) still verify.
 */
/** @caps !io */
function xanStTypesAuditSoundness() {
  const okSrc = ("(data (Opt a) (ONone) (OSome (val a)))\n" + "(struct (Bx a) (val a))\n" + "(data Lst (Empty) (Link (h i64) (tl Lst)))\n" + "(data Tk (TNum (n i64)) (TStr (s str)))\n" + "(def vg-clamp ((v (vec i64))) -> (i64 (>= result 0)) (let ((u (vec-get-or v 0 0))) (if (> u 0) u 0)))\n" + "(def vg-ret ((v (vec i64)) (i i64)) -> i64 (vec-get-or v i 0))\n" + "(def opt-clamp ((o (Opt i64))) -> (i64 (>= result 0)) (match o ((ONone) 0) ((OSome n) (if (< n 0) 0 n))))\n" + "(def opt-sum2 ((o (Opt i64)) (p (Opt i64))) -> (i64 (>= result 0))\n" + "  (match o ((ONone) 0) ((OSome a) (match p ((ONone) 0) ((OSome b) (let ((s (+ a b))) (if (< s 0) 0 s)))))))\n" + "(def bx-clamp ((b (Bx i64))) -> (i64 (>= result 1)) (let ((x (bx-val b))) (if (< x 1) 1 x)))\n" + "(def nil-test ((xs (list i64))) -> (i64 (>= result 0)) (if (equal xs '()) 0 1))\n" + "(def b-truth ((b bool) (x i64)) -> (i64 (>= result 0)) (requires (>= x 0) (< x 1000)) (if b x (+ x 1)))\n" + "(def b-canon ((b bool)) -> bool (if b t nil))\n" + "(def lst-len ((x Lst)) -> (i64 (>= result 0)) (match x ((Empty) 0) ((Link h tl) (let ((r (+ 1 (lst-len tl)))) (if (> r 1000000) 1000000 r)))))\n" + "(def tk-ctor ((x Tk)) -> (i64 (>= result 0)) (match x ((TNum n) 0) ((TStr _) 2)))\n" + "(def opt-diff ((o (Opt i64))) -> (i64 (>= result 0)) (match o ((ONone) 0) ((OSome a) (let ((d (- a a))) (if (< d 0) 0 d)))))\n" + "(data P2or (Pr2 (a i64) (b i64)))\n" + "(data Qor (QA (x i64) (y i64)) (QC))\n" + "(def or-guard-twin () -> (i64 (= result 2)) (match (Pr2 1 9) ((or (Pr2 x _) (Pr2 _ x)) :when (> x 5) 1) (_ 2)))\n" + "(def or-guard-multi () -> (i64 (= result 2)) (match (QA 1 9) ((or (QA x _) (QA _ x)) :when (> x 5) 1) ((QA _ _) 2) ((QC) 3)))\n" + "(def nr-dec ((x i64)) -> (i64 (= result x)) (requires (>= x 0)) (decreases x) x)\n" + "(def down ((n i64)) -> (i64 (= result 0)) (requires (>= n 0)) (decreases n) (if (<= n 0) 0 (down (- n 1))))\n" + "(def pv-of-v ((pv (pvec (vec i64)))) -> (pvec (vec i64)) pv)\n" + "(type (Boxed a) (list a))\n" + "(def boxed-id ((xs (Boxed (list i64)))) -> (Boxed (list i64)) xs)\n" + "(struct Pt2 ((x i64) (y i64)))\n" + "(def pt2-get-x ((p Pt2)) -> (i64 (>= result 0)) (requires (>= (pt2-x p) 0) (< (pt2-x p) 100)) (pt2-x p))\n" + "(def (poly-pos a) ((x a) (n i64 (and (>= n 0) (< n 100)))) -> (i64 (>= result 0)) (+ n 1))\n");
  const okR = xanVerifySource(okSrc);
  const badSrcs = [
    "(def f ((xs (list i64))) -> (i64 (= result 1)) (if (equal xs xs) 1 0))",
    "(type Nums (list i64)) (def f ((xs Nums)) -> (i64 (= result 1)) (if (equal xs xs) 1 0))",
    "(struct Holder (xs (list i64))) (def f ((h Holder)) -> (i64 (= result 1)) (if (equal h h) 1 0))",
    "(data Wrap (Mk (xs (list i64)))) (def f ((w Wrap)) -> (i64 (= result 1)) (if (equal w w) 1 0))",
    "(struct (Box a) (val a)) (def f ((b (Box i64))) -> (i64 (= result 1)) (if (equal (box-val b) (box-val b)) 1 0))",
    "(data (Option a) (None) (Some (val a))) (def f ((o (Option i64))) -> (i64 (= result 1)) (match o ((None) 1) ((Some n) (if (equal n n) 1 0))))",
    "(def f ((v (vec i64))) -> (i64 (= result 1)) (if (= (vec-get-or v 0 0) (vec-get-or v 0 0)) 1 0))",
    "(def f ((v (vec i64))) -> (i64 (= result 1)) (let ((a (vec-get-or v 0 0)) (b (vec-get-or v 1 0))) (if (= (- (+ a b) b) a) 1 0)))",
    "(def f ((v (vec i64))) -> (i64 (= result 1)) (let ((a (vec-get-or v 0 0)) (b (vec-get-or v 1 0))) (if (= (+ a b) (+ b a)) 1 0)))",
    "(def f ((v (vec i64))) -> (i64 (= result 1)) (if (vec-get-or v 0 0) 1 0))",
    "(data (Option a) (None) (Some (val a))) (def (id a) ((x a)) -> a x) (def f ((o (Option i64))) -> (i64 (= result 1)) (match o ((Some n) (let ((m (id n))) (if (= m m) 1 0))) ((None) 1)))",
    "(data (Lst a) (Empty) (Link (h a) (tl (Lst a)))) (def (last-or a) ((xs (Lst a)) (d a)) -> a (match xs ((Empty) d) ((Link h tl) (match tl ((Empty) h) ((Link _ _) (last-or tl d)))))) (def g ((xs (Lst i64))) -> (i64 (= result 1)) (let ((r (last-or xs 0))) (if (= r r) 1 0)))",
    "(def (mk-e a) ((n i64)) -> (list a) (requires (>= n 0)) (decreases n) (if (= n 0) '() (mk-e (- n 1)))) (def gi () -> (list i64) (mk-e 0)) (def f () -> i64 (ensures (= result 1)) (if (equal (gi) (gi)) 1 0))",
    "(data Wrap7 (WLeaf (v i64)) (W1 (x Wrap7)) (W2 (x Wrap7))) (def f ((a Wrap7) (b Wrap7)) -> i64 (requires (equal a b)) (ensures (equal (W2 (W1 a)) (W2 (W1 b)))) 0)",
    "(def f ((v (vec i64))) -> (i64 (= result 0)) (if (> (vec-get-or v 0 0) 1152921504606846975) 1 0))",
    "(def f ((m (map str i64))) -> (i64 (= result 0)) (if (> (map-get-or m \"k\" 0) 1152921504606846975) 1 0))",
    "(def f ((m (map str i64))) -> (i64 (= result 0)) (if (> (get-or m \"k\" 0) 1152921504606846975) 1 0))",
    "(def f ((pv (pvec i64))) -> (i64 (= result 0)) (if (> (pvec-get-or pv 0 0) 1152921504606846975) 1 0))",
    "(def f ((xs (list i64))) -> (i64 (= result 0)) (if (> (list-head-or xs 0) 1152921504606846975) 1 0))",
    "(struct (Box a) (val a)) (def f ((b (Box i64))) -> (i64 (= result 0)) (if (> (box-val b) 1152921504606846975) 1 0))",
    "(data (Option a) (None) (Some (val a))) (def f ((o (Option i64))) -> (i64 (= result 0)) (match o ((None) 0) ((Some n) (if (> n 1152921504606846975) 1 0))))",
    "(def f ((v (vec i64))) -> i64 (fx+ (vec-get-or v 0 0) 1))",
    "(type result i64) (type (fail a) i64) (def fail ((xs (list i64))) -> bool nil) (def (bad z) ((x z)) -> (list (fail result)) nil)",
    "(type (result a) i64) (def result ((x i64)) -> bool nil) (def (bad a) ((a i64)) -> (list (result a)) nil)",
    "(def f ((a bool) (b bool)) -> (i64 (= result 1)) (if (equal a b) (if (eq a b) 1 0) 1))",
    "(def f ((b bool)) -> (i64 (= result 1)) (if (equal b b) 1 0))",
    "(def f ((b bool)) -> (i64 (= result 1)) (if (eq b t) 1 (if b 0 1)))",
    "(def f ((b bool)) -> bool b)",
    "(def f ((b bool)) -> bool (or b nil))",
    "(struct M (n i64) (flag bool)) (def f ((m M)) -> (i64 (= result 1)) (if (eq (m-flag m) t) 1 (if (m-flag m) 0 1)))",
    "(data (Option a) (None) (Some (val a))) (def f ((o (Option bool))) -> (i64 (= result 1)) (match o ((Some t) 1) ((Some _) 1) ((None) 1)))",
    "(struct Mixed (n i64) (tag str)) (def f ((m Mixed)) -> (i64 (= result 1)) (if (equal m m) 1 0))",
    "(data Tok (Num (n i64)) (NilTok)) (def f ((x Tok)) -> (i64 (= result 1)) (if (equal x x) 1 0))",
    "(data Tok (Num (n i64)) (NilTok)) (def f ((x Tok)) -> (i64 (= result 0)) (match x ((NilTok) 0) ((Num n) (if (> n 1152921504606846975) 1 0))))",
    "(data Tok2 (Num2 (n i64)) (Str2 (s str))) (def f ((x Tok2)) -> (i64 (= result 1)) (match x ((Num2 n) 1) ((Str2 s) (if (equal s s) 1 0))))",
    "(struct P2 (a i64) (b i64)) (def f ((p P2)) -> (i64 (= result 1)) (if (equal p p) 1 0))",
    "(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h tl) (match tl ((Empty) 1) (_ (match tl ((Link a b) 1) (_ 0)))))))",
    "(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h tl) (match tl ((Empty) 1) ((Link a b) 1) (_ 0)))))",
    "(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h (Empty)) 1) ((Link h (Link a b)) 1) ((Link h _) 0)))",
    "(data Flag (FA) (FB)) (data Wrap (Mk (fl Flag))) (def f ((w Wrap)) -> (i64 (= result 1)) (match w ((Mk (FA)) :when (= 1 1) 1) ((Mk (FB)) 1) ((Mk _) 0)))",
    "(struct (Cell a) (c a)) (def f ((x (Cell i64))) -> (i64 (= result 1)) (let ((v (cell-c x))) (match (- v v) (0 1) (_ 2))))",
    "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (match (- v v) (0 1) (_ 2)))))",
    "(struct (Cell a) (c a)) (def f ((x (Cell i64))) -> (i64 (= result 1)) (let ((v (cell-c x))) (match (- v v) ((or 0 1) 1) (_ 2))))",
    "(data (Box a) (Bx (v a))) (def f ((x (Box i64))) -> (i64 (= result 1)) (match x ((Bx v) (match (Bx (- v v)) ((Bx 0) 1) ((Bx _) 2)))))",
    "(def f ((v (vec i64))) -> (i64 (= result 1)) (let ((a (vec-get-or v 0 0))) (match (- a a) (0 1) (_ 2))))",
    "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (if (match (- v v) (0 t)) 1 2))))",
    "(data Tk (TNum (n i64)) (TStr (s str))) (def f ((x Tk)) -> (i64 (>= result 0)) (match x ((TNum n) 0) ((TStr \"a\") 1) ((TStr _) 2)))",
    "(def f ((v (vec i64))) -> (i64 (= result 0)) (let ((a (vec-get-or v 0 0))) (- a a)))",
    "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 0)) (match b ((Bx v) (- v v))))",
    "(data P (Pr (a i64) (b i64))) (def f () -> (i64 (= result 1)) (match (Pr 1 9) ((or (Pr x _) (Pr _ x)) :when (> x 5) 1) (_ 2)))",
    "(data Q (QA (x i64) (y i64)) (QC)) (def f () -> (i64 (= result 1)) (match (QA 1 9) ((or (QA x _) (QA _ x)) :when (> x 5) 1) ((QA _ _) 2) ((QC) 3)))",
    "(struct Ps (a i64) (s str)) (struct (Cell a) (c a)) (def f ((x (Cell Ps))) -> (i64 (= result 1)) (if (match (cell-c x) ((Ps a s) t)) 1 2))",
    "(struct Ps (a i64) (s str)) (data (Box a) (Bx (v a))) (def f ((b (Box Ps))) -> (i64 (= result 1)) (match b ((Bx p) (if (match p ((Ps x y) t)) 1 2))))",
    "(struct Ps (a i64) (s str)) (struct Wrapper (inner Ps) (n i64)) (def f ((o Wrapper)) -> (i64 (= result 1)) (if (match o ((Wrapper (Ps a s) n) t)) 1 2))",
    "(def f ((x i64)) -> (i64 (= result x)) (decreases -1) x)",
    "(def f ((n i64)) -> (i64 (= result 0)) (decreases n) (if (<= n 0) 0 (f (- n 1))))",
    "(def f ((n i64)) -> i64 (requires (>= n 0)) (decreases (- n 10)) n)"
  ];
  const badR = xanStAllRejected(badSrcs, 0n);
  const ok = (al_truthy(head(okR)) ? head(badR) : null);
  return xanStReport("types-audit-v01-v10-soundness", ok, (al_truthy(ok) ? (() => {
    const v = tail(okR);
    return ("defuns=" + String(al_at(v, 0n)) + " specs=" + String(al_at(v, 1n)) + " vcs=" + String(al_at(v, 3n)) + " rejected=" + String(tail(badR)) + "/" + String(xanProperListLen(badSrcs)));
  })() : ((head(okR) === null) ? ("positive suite failed: " + tail(okR)) : tail(badR))));
}

/**
 * Neon-audit #5: a nested `else` match pattern binds like any variable (the old wildcard reading proved false
 * contracts), a bare top-level `else` head stays the catch-all, and asymmetric `or` alternatives fail closed.
 */
/** @caps (!io !try) */
function xanStElseOrPatterns() {
  const okSrc = ("(data WrapE (WrapElse (item i64)))\n" + "(def else-pat-id ((n i64)) -> i64 (ensures (= result n))\n" + "  (let ((else 1)) (match (WrapElse n) ((WrapElse else) else))))\n" + "(def else-top ((n i64)) -> i64 (ensures (= result 7)) (let ((else 7)) (match n (else else))))\n" + "(def or-else-sym ((n i64)) -> i64 (ensures (= result n)) (let ((else 1)) (match n ((or else else) else))))\n" + "(data W10 (A10 (x i64)) (B10 (x i64)) (C10))\n" + "(def or-else-nested ((n i64)) -> i64 (ensures (= result n))\n" + "  (let ((else 1)) (match (B10 n) ((or (A10 else) (B10 else)) else) (_ 0))))\n");
  const okR = xanVerifySource(okSrc);
  const badSrcs = [
    "(data WrapE (WrapElse (item i64))) (def bad-else-pat ((w WrapE)) -> i64 (ensures (= result 1)) (let ((else 1)) (match w ((WrapElse else) else))))",
    "(data WrapE (WrapElse (item i64))) (def bad-else-id ((n i64)) -> i64 (ensures (= result 1)) (let ((else 1)) (match (WrapElse n) ((WrapElse else) else))))",
    "(data Col6 (Red6) (Blue6)) (def bad-or-else-asym ((c Col6)) -> i64 (let ((else 1)) (match c ((or Red6 else) else))))",
    "(data W7 (A7 (x i64)) (B7 (y i64))) (def bad-or-asym ((v W7)) -> i64 (let ((x 1)) (match v ((or (A7 x) (B7 y)) x))))",
    "(data W8 (A8 (x i64)) (B8 (y i64))) (data Wr8 (Wr8c (w W8))) (def bad-or-nested-asym ((v Wr8)) -> i64 (let ((else 1)) (match v ((Wr8c (or (A8 else) (B8 y))) else))))",
    "(data Pr9 (Pr9c (a i64) (b i64))) (def bad-guarded-or ((a i64) (b i64)) -> i64 (requires (and (>= a 0) (< a 100) (>= b 0) (< b 100))) (ensures (or (> result 0) (< b 1))) (match (Pr9c a b) ((or (Pr9c x _) (Pr9c _ x)) :when (>= x 1) x) (_ 0)))"
  ];
  const badR = xanStAllRejected(badSrcs, 0n);
  const ok = (al_truthy(head(okR)) ? head(badR) : null);
  return xanStReport("else-or-pattern-semantics", ok, (al_truthy(ok) ? ("nested else binds (true specs proved, false specs refused), top-level else catch-all, asymmetric or rejected=" + String(tail(badR)) + "/" + String(xanProperListLen(badSrcs))) : ((head(okR) === null) ? ("valid else/or patterns failed: " + String(tail(okR))) : tail(badR))));
}

/** Test 14: T7 typing and effect parity ((? T), (tuple ...), future/(future T), 3-arg fn & !e, typed lambda, values + bind/mv-let). */
/** @caps !io */
function xanStT7Types() {
  const okSrc = ("(type MaybeI (? i64))\n" + "(type (OptA a) (? a))\n" + "(def opt-val ((flag bool) (x i64)) -> (? i64) (if flag x nil))\n" + "(def opt-nil () -> (? i64) nil)\n" + "(def opt-col-direct ((x (? (? i64)))) -> (? i64) x)\n" + "(def opt-col-alias ((x (? MaybeI))) -> (? i64) x)\n" + "(def opt-col-param ((x (OptA (OptA i64)))) -> (? i64) x)\n" + "(def opt-narrow-if ((x (? i64))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (if (null x) 0 (if (>= x 0) x 0)))\n" + "(def opt-narrow-not ((x (? i64))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (if (not (null x)) (if (and (>= x 0) (< x 1000)) (+ x 1) 0) 0))\n" + "(def opt-narrow-cond ((x (? i64))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (cond ((null x) 0) ((>= x 0) x) (t 0)))\n" + "(def opt-narrow-req ((x (? i64))) -> i64\n" + "  (requires (not (null x)))\n" + "  (ensures (>= result 0))\n" + "  (if (>= x 0) x 0))\n" + "(def opt-and-narrow ((x (? i64))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (if (and (not (null x)) (> x 0)) x 0))\n" + "(def opt-req-multi ((x (? i64))) -> i64\n" + "  (requires (not (null x)) (>= x 0) (< x 100))\n" + "  (ensures (= result (+ x 1)))\n" + "  (+ x 1))\n" + "(def io-case-shadow ((s sym)) -> i64 !io\n" + "  (let ((lambda 1)) (case s (bind lambda) (else 0))))\n" + "(def opt-bool-ok ((b (? bool))) -> (? bool)\n" + "  (if (null b) nil (if b t nil)))\n" + "(def opt-bool-truth ((b (? bool))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (if (null b) 0 (if b 1 2)))\n" + "(def one-val-ok ((x i64)) -> (values i64)\n" + "  (requires (and (>= x 0) (< x 100)))\n" + "  (ensures (= result (+ x 1)))\n" + "  (values (+ x 1)))\n" + "(def one-val-lam-ok () -> (fn (i64) (values i64))\n" + "  (lambda ((x i64)) -> (values i64) (values x)))\n" + "(type PairRet (values i64 str))\n" + "(def pair-ret-alias ((x i64)) -> PairRet (values x \"a\"))\n" + "(def use-pair-ret-alias ((x i64)) -> i64\n" + "  (requires (and (>= x 0) (< x 100)))\n" + "  (ensures (= result (+ x 1)))\n" + "  (bind ((n i64) (s str)) (pair-ret-alias x) (+ n 1)))\n" + "(def (poly-rec-opt a) ((n i64) (x a)) -> (? a)\n" + "  (requires (>= n 0))\n" + "  (decreases n)\n" + "  (if (= n 0) x (poly-rec-opt (- n 1) x)))\n" + "(struct SFutOk (f (future i64)))\n" + "(data DFutOk (DFOkNone) (DFOkSome (f (future i64))))\n" + "(def async-sfut ((s SFutOk)) -> SFutOk !actors s)\n" + "(def async-dfut ((d DFutOk)) -> DFutOk !actors d)\n" + "(module t7shadow\n" + "  (export sh-eff)\n" + "  (def sh-eff () -> i64 !io\n" + "    (let ((lambda 1) (bind 2) (mv-let 3))\n" + "      (+ lambda (+ bind mv-let)))))\n" + "(def opt-call-narrow ((flag bool) (x i64)) -> i64\n" + "  (requires (and (>= x 0) (< x 100)))\n" + "  (ensures (>= result 0))\n" + "  (let ((m (opt-val flag x))) (if (null m) 0 m)))\n" + "(type IntStr (tuple i64 str))\n" + "(def mk-tup ((x i64)) -> IntStr (vec x \"ok\"))\n" + "(def mk-tup-lit () -> (tuple i64 str) #(10 \"hi\"))\n" + "(def tup-len-vc ((tp (tuple i64 str))) -> i64\n" + "  (ensures (= result 2))\n" + "  (vec-len tp))\n" + "(def tup-len-poly ((tp (tuple i64 str bool))) -> i64\n" + "  (ensures (and (= result 3) (= (length tp) 3)))\n" + "  (len tp))\n" + "(def tup-ref-const ((x i64)) -> i64\n" + "  (requires (and (>= x 0) (< x 100)))\n" + "  (ensures (= result (+ x 1)))\n" + "  (let ((tp (mk-tup x))) (+ (vec-ref tp 0) 1)))\n" + "(def tup-ref-param ((tp (tuple i64 str))) -> i64\n" + "  (requires (and (>= (vec-ref tp 0) 0) (< (vec-ref tp 0) 100)))\n" + "  (ensures (>= result 1))\n" + "  (+ (vec-ref tp 0) 1))\n" + "(def tup-ref-str ((tp (tuple i64 str))) -> str (vec-ref tp 1))\n" + "(def tup-homog-dyn ((tp (tuple i64 i64)) (i i64)) -> i64\n" + "  (requires (and (>= i 0) (< i 2)))\n" + "  (vec-ref tp i))\n" + "(def tup-nested () -> (tuple i64 (tuple i64 str)) (vec 1 (vec 2 \"z\")))\n" + "(def tup-opt-slot ((flag bool)) -> (tuple (? i64) str) (vec (if flag 5 nil) \"a\"))\n" + "(type FutI (future i64))\n" + "(def async-bare ((f future)) -> future !actors f)\n" + "(def async-typed ((f (future i64))) -> FutI !actors f)\n" + "(def fn-empty-eff ((g (fn (i64) i64 ()))) -> (fn (i64) i64) g)\n" + "(def fn-pure-eff ((g (fn (i64) i64 !pure))) -> (fn (i64) i64 ()) g)\n" + "(def fn-io-eff ((g (fn (i64) i64 !io))) -> (fn (i64) i64 !io) g)\n" + "(def fn-pure-to-io ((g (fn (i64) i64))) -> (fn (i64) i64 !io) g)\n" + "(def (id-eff a !e) ((g (fn (a) a !e))) -> (fn (a) a !e) g)\n" + "(def- (eff-order !e) ((g (fn (i64) i64 (!e !io)))) -> (fn (i64) i64 (!io !e)) g)\n" + "(defun (run-eff a !e) ((g (fn (a) a !e)) (x a)) -> a !e x)\n" + "(defun-local (run-io-eff a !e) ((g (fn (a) a (!io !e))) (x a)) -> a (!io !e) (print x) x)\n" + "(def mk-adder () -> (fn (i64) i64)\n" + "  (lambda ((x i64)) -> i64 (if (and (>= x -1000) (< x 1000)) (+ x 1) 0)))\n" + "(def mk-id-lam () -> (fn (i64) i64) (lambda ((x i64)) x))\n" + "(def mk-mixed-lam () -> (fn (i64 str) i64) (lambda ((x i64) y) -> i64 x))\n" + "(def use-mixed-let () -> i64 (ensures (= result 1)) (let ((g (lambda ((x i64) y) -> i64 x))) 1))\n" + "(def mk-thread-lam () -> (fn (i64) i64)\n" + "  (lambda ((x i64)) -> i64 (if (and (>= x 0) (< x 100)) (->> x (+ 1)) 0)))\n" + "(def pair-val ((x i64)) -> (values i64 str) (values x \"ok\"))\n" + "(def use-bind-vc ((x i64)) -> i64\n" + "  (requires (and (>= x 0) (< x 100)))\n" + "  (ensures (= result (+ x 1)))\n" + "  (bind ((n i64) (s str)) (pair-val x) (+ n 1)))\n" + "(def use-mvlet-mixed ((x i64)) -> i64\n" + "  (requires (and (>= x 0) (< x 100)))\n" + "  (ensures (= result (+ x 2)))\n" + "  (mv-let (n (s str)) (pair-val x) (->> n (+ 2))))\n" + "(def divmod-v ((a i64) (b i64)) -> (values i64 i64)\n" + "  (requires (and (> b 0) (>= a 0) (< a 1000)))\n" + "  (values (/ a b) (mod a b)))\n" + "(def use-divmod ((a i64) (b i64)) -> i64\n" + "  (requires (and (> b 0) (< b 100) (>= a 0) (< a 1000)))\n" + "  (ensures (= result a))\n" + "  (bind ((q i64) (r i64)) (divmod-v a b) (+ (* q b) r)))\n" + "(def bind-opt-slot () -> i64\n" + "  (ensures (= result 10))\n" + "  (bind ((a i64) (b (? i64))) (values 10 nil) (if (null b) a (+ a b))))\n" + "(def cond-opt-fall ((x i64)) -> ((? i64) (or (null result) (> result 0)))\n" + "  (cond ((> x 0) x)))\n" + "(module t7m\n" + "  (export NumM wrap-m)\n" + "  (type NumM i64)\n" + "  (def (eff-m !e) ((g (fn (NumM) NumM !e)) (x NumM)) -> NumM !e x)\n" + "  (def wrap-m ((x NumM)) -> (tuple (? NumM) str)\n" + "    (bind ((a NumM) (s str)) (values x \"m\")\n" + "      (let ((f (lambda ((z NumM)) -> NumM z))) (vec a s)))))\n" + "(import t7m :as m7)\n" + "(def use-m7 ((x m7/NumM)) -> i64\n" + "  (ensures (= result 2))\n" + "  (vec-len (m7/wrap-m x)))\n");
  const okR = xanVerifySource(okSrc);
  const badSrcs = [
    "(def bad ((x ?)) -> i64 0)",
    "(def bad ((x (?))) -> i64 0)",
    "(def bad ((x (? i64 str))) -> i64 0)",
    "(def bad ((x (? !vec))) -> i64 0)",
    "(def bad ((x (? (!vec i64)))) -> i64 0)",
    "(type UV (!vec i64)) (def bad ((x (? UV))) -> i64 0)",
    "(type ? i64)",
    "(def bad ((x (? i64))) -> i64 (+ x 1))",
    "(def bad ((x (? i64))) -> bool (< x 10))",
    "(def bad ((x (? i64))) -> i64 x)",
    "(def bad ((b bool)) -> (? i64) b)",
    "(def bad ((x (? i64))) -> i64 (if (null x) (+ x 1) 0))",
    "(def bad ((x (? i64))) -> i64 (cond ((null x) (+ x 1)) (t 0)))",
    "(def bad ((v i64-vec) (i (? i64))) -> i64 (i64-vec-ref v i))",
    "(def bad ((v (? i64-vec))) -> i64 (i64-vec-len v))",
    "(def bad ((tp (? (tuple i64 str)))) -> i64 (vec-ref tp 0))",
    "(def bad () -> (? i64) (+ 1152921504606846975 1))",
    "(def bad ((tp tuple)) -> i64 0)",
    "(def bad ((tp (tuple))) -> i64 0)",
    "(def bad ((tp (tuple i64 !vec))) -> i64 0)",
    "(def bad ((tp (tuple (!vec i64)))) -> i64 0)",
    "(type UV (!vec i64)) (def bad ((tp (tuple i64 UV))) -> i64 0)",
    "(type tuple i64)",
    "(def bad ((tp (tuple i64 str))) -> i64 (vec-ref tp 2))",
    "(def bad ((tp (tuple i64 str))) -> i64 (vec-ref tp -1))",
    "(def bad ((tp (tuple i64 str)) (i i64)) -> i64 (requires (and (>= i 0) (< i 2))) (vec-ref tp i))",
    "(def bad ((tp (tuple i64 i64)) (i i64)) -> i64 (vec-ref tp i))",
    "(def bad () -> (tuple i64 str) (vec \"oops\" \"hi\"))",
    "(def bad () -> (tuple i64 str) #(\"oops\" \"hi\"))",
    "(def bad () -> (tuple i64 str) (vec 1))",
    "(def bad () -> (tuple i64 str) #(1 \"hi\" 3))",
    "(def bad ((tp (tuple i64 str))) -> i64 (ensures (= result 3)) (vec-len tp))",
    "(def bad () -> (tuple i64 str) (vec (+ 1152921504606846975 1) \"hi\"))",
    "(def bad-utd-tup ((v (vec i64))) -> (i64 (= result 0)) (bind ((tp (tuple i64 str))) (values (vec (vec-get-or v 0 0) \"hi\")) (if (> (vec-ref tp 0) 1152921504606846975) 1 0)))",
    "(def bad ((f future)) -> future f)",
    "(def bad ((f (future i64))) -> (future i64) f)",
    "(def bad ((f (? (future i64)))) -> i64 0)",
    "(def bad ((tp (tuple i64 (future str)))) -> i64 0)",
    "(def bad ((x i64)) -> i64 (force (future x)))",
    "(def bad ((x i64)) -> i64 (await (spawn-future x)))",
    "(def bad ((f (future))) -> i64 !actors 0)",
    "(def bad ((f (future i64 str))) -> i64 !actors 0)",
    "(def bad ((f (future !vec))) -> i64 !actors 0)",
    "(type UV (!vec i64)) (def bad ((f (future UV))) -> i64 !actors 0)",
    "(type future i64)",
    "(def bad ((g (fn (i64) i64 !e))) -> i64 0)",
    "(def bad ((g (fn (i64) i64 (!io !e)))) -> i64 0)",
    "(def bad ((x i64)) -> i64 !e x)",
    "(def (bad !e) ((g (fn (i64) i64 !other))) -> i64 0)",
    "(def (bad !e) ((x i64)) -> i64 !other x)",
    "(def bad ((g (fn (i64) i64 (!pure !io)))) -> i64 0)",
    "(def bad ((g (fn (i64) i64 (!pure)))) -> i64 0)",
    "(def bad ((g (fn (i64) i64 !vec))) -> i64 0)",
    "(def (bad !io) ((x i64)) -> i64 x)",
    "(def (bad !pure) ((x i64)) -> i64 x)",
    "(def (bad !vec) ((x i64)) -> i64 x)",
    "(def (bad !i64-vec) ((x i64)) -> i64 x)",
    "(def (bad !e !e) ((x i64)) -> i64 x)",
    "(def (bad !) ((x i64)) -> i64 x)",
    "(struct (S !io) (x i64))",
    "(data (D !vec) (Mk (x i64)))",
    "(type (Tz !e !e) (fn (i64) i64 !e))",
    "(def (bad !e) ((x !e)) -> !e x)",
    "(def bad ((g (fn (i64) i64 !io))) -> (fn (i64) i64) g)",
    "(def (bad !e) ((x i64)) -> i64 !e (ensures (= result x)) x)",
    "(def (ef !e) ((x i64)) -> i64 !e x) (def bad ((x i64)) -> i64 (ef x))",
    "(def bad () -> i64 (let ((g (lambda ((v !vec)) 0))) 0))",
    "(def bad () -> i64 (let ((g (lambda ((v (!vec i64))) -> i64 0))) 0))",
    "(type UV (!vec i64)) (def bad () -> i64 (let ((g (lambda ((v UV)) -> i64 0))) 0))",
    "(def bad () -> i64 !io (let ((g (lambda ((v !vec)) 0))) 0))",
    "(def bad () -> (fn (i64) str) (lambda ((x i64)) -> str x))",
    "(def bad () -> (fn (i64) i64) (lambda ((x i64)) -> i64 (+ x 1)))",
    "(def bad () -> (fn (i64) i64) (lambda ((x i64)) -> i64 (/ x 0)))",
    "(def bad () -> (fn (i64) i64) (lambda ((x i64) (x str)) -> i64 x))",
    "(def bad () -> (fn (i64) i64) (lambda ((x i64)) -> i64))",
    "(def bad () -> i64 (let ((g (lambda ((f (future i64))) -> i64 0))) 0))",
    "(def bad () -> i64 (let ((g (lambda ((h (fn (i64) i64 !e))) -> i64 0))) 0))",
    "(def bad () -> (values) 0)",
    "(def bad () -> i64 (values))",
    "(def bad () -> (values i64 !vec) (values 1 nil))",
    "(def bad () -> i64 (bind ((v !vec)) (values nil) 0))",
    "(def bad () -> i64 (mv-let ((v (!vec i64))) (values nil) 0))",
    "(type UV (!vec i64)) (def bad () -> i64 (bind ((v UV)) (values 1) 0))",
    "(def pair-v ((x i64)) -> (values i64 str) (values x \"ok\")) (def bad () -> i64 (bind ((a str) (b i64)) (pair-v 1) b))",
    "(def pair-v ((x i64)) -> (values i64 str) (values x \"ok\")) (def bad () -> i64 (bind ((a i64)) (pair-v 1) a))",
    "(def pair-v ((x i64)) -> (values i64 str) (values x \"ok\")) (def bad () -> i64 (bind ((a i64) (b str) (c i64)) (pair-v 1) a))",
    "(def pair-v ((x i64)) -> (values i64 str) (values x \"ok\")) (def bad () -> i64 (bind ((a i64) (a str)) (pair-v 1) 0))",
    "(def pair-v ((x i64)) -> (values i64 str) (values x \"ok\")) (def bad ((x i64)) -> i64 (requires (and (>= x 0) (< x 100))) (ensures (= result x)) (bind ((n i64) (s str)) (pair-v x) (+ n 1)))",
    "(def bad () -> (values i64 str) (values (+ 1152921504606846975 1) \"a\"))",
    "(def bad ((x (values i64 i64))) -> i64 0)",
    "(struct SVal (x (values i64 i64)))",
    "(data DVal (MkV (x (values i64 i64))))",
    "(def bad ((x (? (values i64 i64)))) -> i64 0)",
    "(def bad ((x (tuple (values i64 i64)))) -> i64 0)",
    "(def bad ((x (vec (values i64 i64)))) -> i64 0)",
    "(def bad () -> i64 (bind ((a (values i64 i64))) (values 1) 0))",
    "(def bad () -> i64 (let ((g (lambda ((x (values i64 i64))) 0))) 0))",
    "(type PR (values i64 i64)) (def bad ((x PR)) -> i64 0)",
    "(type PR (values i64 i64)) (struct SPR (x PR))",
    "(def bad () -> i64 (let ((p (values 1 42))) 0))",
    "(def pair-ii ((x i64)) -> (values i64 i64) (values x 42)) (def bad ((x i64)) -> i64 (let ((p (pair-ii x))) 0))",
    "(def (id a) ((x a)) -> a x) (def bad () -> i64 (bind (a b) (id (values 1 42)) a))",
    "(def (id a) ((x a)) -> a x) (def pair-ii ((x i64)) -> (values i64 i64) (values x 42)) (def bad ((x i64)) -> i64 (bind (a b) (id (pair-ii x)) a))",
    "(def bad () -> i64 (match (values 1 42) (_ 0)))",
    "(def bad () -> i64 (case (values 1 42) (else 0)))",
    "(def pair-ii ((x i64)) -> (values i64 i64) (values x 42)) (def bad ((x i64)) -> i64 (bind ((a i64) (b i64)) (values (pair-ii x) 1) (+ a b)))",
    "(def pair-ii ((x i64)) -> (values i64 i64) (values x 42)) (def bad ((x i64)) -> (values i64 i64) (values (pair-ii x)))",
    "(def bad ((x i64)) -> (values i64 i64) (ensures (= 1 1)) (values x 42))",
    "(def c2-f1 ((tp (tuple i64 str))) -> (i64 (= result 0)) (if (> (vec-ref tp 0) 1152921504606846975) 1 0))",
    "(def c2-f2 ((tp (tuple i64 str))) -> (i64 (= result 1)) (if (equal (vec-ref tp 0) (vec-ref tp 0)) 1 0))",
    "(def c2-f3 ((tp (tuple i64 str))) -> i64 (fx+ (vec-ref tp 0) 0))",
    "(def c2-f4 ((tp (tuple (tuple i64 i64) str))) -> i64 (vec-len (vec-ref tp 0)))",
    "(def c2-f5 ((tp (tuple i64 i64)) (i i64)) -> (i64 (= result 0)) (requires (and (>= i 0) (< i 2))) (if (> (vec-ref tp i) 1152921504606846975) 1 0))",
    "(def take-t ((tp (tuple i64 str))) -> i64 (vec-len tp)) (def c2-ex-call ((v (vec i64))) -> i64 (take-t (vec (vec-get-or v 0 0) \"hi\")))",
    "(def c2-ex-ret ((v (vec i64))) -> (tuple i64 str) (vec (vec-get-or v 0 0) \"hi\"))",
    "(def c2-ex-ens ((tp (tuple i64 str))) -> (tuple i64 str) (ensures (equal (vec-ref result 0) (vec-ref result 0))) tp)",
    "(struct STup (tp (tuple i64 str))) (def c2-ex-struct-mk ((v (vec i64))) -> STup (make-STup (vec (vec-get-or v 0 0) \"hi\")))",
    "(struct STup (tp (tuple i64 str))) (def c2-ex-struct-get ((s STup)) -> i64 (vec-len (STup-tp s)))",
    "(def take-opt ((x (? i64))) -> i64 (if (null x) 0 x)) (def c3-ovf () -> i64 (take-opt (+ 1152921504606846975 1)))",
    "(def take-opt ((x (? i64))) -> i64 (if (null x) 0 x)) (def c3-utd-arg ((v (vec i64))) -> i64 (take-opt (vec-get-or v 0 0)))",
    "(def c3-utd-ret ((v (vec i64))) -> (? i64) (vec-get-or v 0 0))",
    "(def c3-utd-lam ((v (vec i64))) -> (fn () (? i64)) (lambda () -> (? i64) (vec-get-or v 0 0)))",
    "(struct SOpt (x (? i64))) (def c3-struct-ovf () -> SOpt (make-SOpt (+ 1152921504606846975 1)))",
    "(def c4-def () -> (values i64) (+ 1152921504606846975 1))",
    "(def c4-def-v () -> (values i64) (values (+ 1152921504606846975 1)))",
    "(def c4-lam () -> (fn () (values i64)) (lambda () -> (values i64) (+ 1152921504606846975 1)))",
    "(def c4-opt () -> (values (? i64)) (+ 1152921504606846975 1))",
    "(def c5-lam-exp () -> (fn () (values i64 str)) (lambda () -> (values i64 str) (values (+ 1152921504606846975 1) \"a\")))",
    "(def c5-lam-inf () -> i64 (let ((g (lambda () (values (+ 1152921504606846975 1) 0)))) 0))",
    "(def c5-lam-opt () -> (fn () (values (? i64) str)) (lambda () -> (values (? i64) str) (values (+ 1152921504606846975 1) \"a\")))",
    "(def (id-mv a) ((x a)) -> (values a i64) (values x 0)) (def c6-mv ((v (vec i64))) -> (i64 (= result 0)) (bind (m k) (id-mv (vec-get-or v 0 0)) (if (> m 1152921504606846975) 1 0)))",
    "(def (rmv a) ((n i64) (x a)) -> (values a i64) (requires (>= n 0)) (decreases n) (if (= n 0) (values x 0) (rmv (- n 1) x))) (def c6-rmv ((v (vec i64))) -> (i64 (= result 0)) (bind (m k) (rmv 1 (vec-get-or v 0 0)) (if (> m 1152921504606846975) 1 0)))",
    "(def (id-opt a) ((x a)) -> (? a) x) (def c6-opt ((v (vec i64))) -> (i64 (= result 0)) (let ((o (id-opt (vec-get-or v 0 0)))) (if (null o) 0 (if (> o 1152921504606846975) 1 0))))",
    "(def (ropt a) ((n i64) (x a)) -> (? a) (requires (>= n 0)) (decreases n) (if (= n 0) x (ropt (- n 1) x))) (def c6-ropt ((v (vec i64))) -> (i64 (= result 0)) (let ((o (ropt 1 (vec-get-or v 0 0)))) (if (null o) 0 (if (> o 1152921504606846975) 1 0))))",
    "(def (id-tup a) ((x a)) -> (tuple a i64) (vec x 0)) (def c6-tup ((v (vec i64))) -> (i64 (= result 0)) (let ((tp (id-tup (vec-get-or v 0 0)))) (if (> (vec-ref tp 0) 1152921504606846975) 1 0)))",
    "(def (rtup a) ((n i64) (x a)) -> (tuple a i64) (requires (>= n 0)) (decreases n) (if (= n 0) (vec x 0) (rtup (- n 1) x))) (def c6-rtup ((v (vec i64))) -> (i64 (= result 2)) (vec-len (rtup 1 (vec-get-or v 0 0))))",
    "(def h1-bool () -> i64 (let ((g (lambda ((b bool)) b))) 0))",
    "(def h1-int () -> i64 (let ((g (lambda ((v (vec i64))) (vec-get-or v 0 0)))) 0))",
    "(def h1-mv () -> i64 (let ((g (lambda ((v (vec i64))) (values (vec-get-or v 0 0) 0)))) 0))",
    "(def h2-ret ((b (? bool))) -> (? bool) b)",
    "(def h2-eq ((b (? bool))) -> (i64 (= result 1)) (if (null b) 1 (if (eq b t) 1 (if b 0 1))))",
    "(struct SB (flag (? bool))) (def h2-st-ret ((s SB)) -> (? bool) (SB-flag s))",
    "(struct SB (flag (? bool))) (def h2-st-eq ((s SB)) -> (i64 (= result 1)) (let ((f (SB-flag s))) (if (null f) 1 (if (eq f t) 1 (if f 0 1)))))",
    "(struct SFut (f (future i64))) (def h3-s ((s SFut)) -> SFut s)",
    "(struct SFut (f (future i64))) (struct OuterF (s SFut)) (def h3-nested ((o OuterF)) -> OuterF o)",
    "(data DFut (DFNone) (DFSome (f (future i64)))) (def h3-d ((d DFut)) -> DFut d)",
    "(data DFut (DFNone) (DFSome (f (future i64)))) (def h3-ctor () -> i64 (let ((d (DFNone))) 0))",
    "(module m2sh (def bad () -> i64 (let ((lambda 1)) (lambda 2))))",
    "(module m2sh2 (def bad () -> i64 (let ((bind 1)) (bind 2))))",
    "(def m3-pure-bare () -> i64 (let ((g (lambda ((x i64)) -> !vec x))) 0))",
    "(def m3-pure-param () -> i64 (let ((g (lambda ((x i64)) -> (!vec i64) x))) 0))",
    "(type UV (!vec i64)) (def m3-pure-alias () -> i64 (let ((g (lambda ((x i64)) -> UV x))) 0))",
    "(def m3-eff-bare () -> i64 !io (let ((g (lambda ((x i64)) -> !vec x))) 0))",
    "(def m3-eff-param () -> i64 !io (let ((g (lambda ((x i64)) -> (!vec i64) x))) 0))",
    "(type UV (!vec i64)) (def m3-eff-alias () -> i64 !io (let ((g (lambda ((x i64)) -> UV x))) 0))",
    "(def launder-v1 ((v (vec i64))) -> (values i64) (vec-get-or v 0 0)) (def bad-v1 ((v (vec i64))) -> (i64 (= result 0)) (if (> (launder-v1 v) 1152921504606846975) 1 0))",
    "(def launder-mv ((n i64) (v (vec i64))) -> (values i64 i64) (requires (>= n 0)) (decreases n) (if (= n 0) (values (vec-get-or v 0 0) 0) (launder-mv (- n 1) v))) (def bad-mv ((v (vec i64))) -> (i64 (= result 0)) (bind ((x i64) (y i64)) (launder-mv 0 v) (if (> x 1152921504606846975) 1 0)))",
    "(def bad-lam-unann-param () -> (fn (i64) i64) (lambda (x) -> i64 (if (> x 1152921504606846975) (/ 1 0) 0)))",
    "(def bad-lam-unann-ret ((v (vec i64))) -> (fn () i64) (lambda () (vec-get-or v 0 0)))"
  ];
  const badR = xanStAllRejected(badSrcs, 0n);
  const eqM1 = xanVerifyOptEquiv("(def opt-inc ((x (? i64))) -> i64 (requires (not (null x)) (>= x 0) (< x 100)) (fx* x 2))", "(def opt-inc ((x (? i64))) -> i64 (requires (not (null x)) (>= x 0) (< x 100)) (fxshl x 1))");
  const ok = (al_truthy(head(okR)) ? (al_truthy(head(badR)) ? head(eqM1) : null) : null);
  return xanStReport("t7-types-values-nullable-tuple-lambda-eff", ok, (al_truthy(ok) ? (() => {
    const v = tail(okR);
    return ("defuns=" + String(al_at(v, 0n)) + " specs=" + String(al_at(v, 1n)) + " vcs=" + String(al_at(v, 3n)) + " rejected=" + String(tail(badR)) + "/" + String(xanProperListLen(badSrcs)) + " equiv_m1=ok");
  })() : ((head(okR) === null) ? ("positive suite failed: " + tail(okR)) : ((head(eqM1) === null) ? ("M1 equiv failed: " + tail(eqM1)) : tail(badR)))));
}

/**
 * Round-6 soundness & regression suite: intra-clause `(or ...)` V-05 bypass rejection, exact impure op names
 * (`Node` ADT variant), n-ary subtraction, `(pair A B)` cons, bidirectional `if` ADT inference, empty `case` keys,
 * `cond`/`case` list fallthrough, and multi-field nested `(or ...)` ADT exhaustiveness.
 */
/** @caps (!io !try) */
function xanStR6SoundnessAndRegressions() {
  const okSrc = ("(data (Tree a) (Leaf (v a)) (Node (l (Tree a)) (r (Tree a))))\n" + "(def tree-leaf-p ((t0 (Tree i64))) -> i64 (ensures (or (= result 0) (= result 1))) (match t0 ((Leaf _) 1) ((Node _ _) 0)))\n" + "(type IntOp (fn (i64) i64))\n" + "(type BinOp (fn (i64 i64) i64))\n" + "(def keep-pair-fn ((f IntOp) (g BinOp)) -> (pair IntOp BinOp) (cons f g))\n" + "(def cond-list ((x i64)) -> (list i64) (ensures (>= (len result) 0)) (cond ((> x 0) (list x))))\n" + "(def case-list ((x i64)) -> (list i64) (ensures (>= (len result) 0)) (case x (1 (list x)) (() (list 9))))\n" + "(data (OptR6 a) (NoneR6) (SomeR6 (v a)))\n" + "(def phantom-let ((x i64)) -> (OptR6 i64) (let ((o (if (> x 0) (NoneR6) (SomeR6 x)))) o))\n" + "(data ColR6 (RedR6) (GreenR6) (BlueR6))\n" + "(data WrapR6 (WrR6 (c ColR6) (n i64)))\n" + "(def wrap-score ((w WrapR6)) -> i64 (ensures (and (>= result 0) (<= result 2)))\n" + "  (match w ((WrR6 (or RedR6 GreenR6) n) :when (> n 0) 2) ((WrR6 (or RedR6 GreenR6) _) 1) ((WrR6 BlueR6 _) 0)))\n" + "(def sub3 ((a i64) (b i64) (c i64)) -> i64\n" + "  (requires (and (>= a 0) (<= a 100) (>= b 0) (<= b 100) (>= c 0) (<= c 100)))\n" + "  (ensures (= result (- (- a b) c))) (- a b c))\n");
  const okR = xanVerifySource(okSrc);
  const badSrcs = [
    "(data ColE (RedE) (BlueE)) (data (QuadE a) (MkQE (c a) (d ColE) (u i64) (v i64))) (def evil ((q (QuadE ColE))) -> i64 (ensures (= result 1)) (match q ((MkQE c _ _ _) (match (MkQE c (RedE) 1 0) ((or (MkQE RedE RedE x _) (MkQE BlueE RedE x _) (MkQE _ _ _ x)) x)))))",
    "(data ColE (RedE) (BlueE)) (data (TrioE a) (MkTE (c a) (u i64) (v i64))) (def evil2 ((tr (TrioE ColE))) -> i64 (ensures (= result 1)) (match tr ((MkTE c _ _) (match (MkTE c 1 0) ((or (MkTE RedE x _) (MkTE BlueE x _) (MkTE _ _ x)) x)))))",
    "(data ColE (RedE) (BlueE)) (data (BoxE a) (MkBE (c a))) (def evil3 ((b (BoxE ColE))) -> i64 (ensures (= result 1)) (match b ((or (MkBE RedE) (MkBE BlueE) _) 1)))",
    "(data ColE (RedE) (BlueE)) (data (BoxE a) (MkBE (c a))) (def evil4 ((b (BoxE ColE))) -> i64 (ensures (= result 1)) (match b ((MkBE (or RedE BlueE _)) 1)))",
    "(data ColR6 (RedR6) (GreenR6) (BlueR6)) (data WrapR6 (WrR6 (c ColR6) (n i64))) (def bad-wrap ((w WrapR6)) -> i64 (match w ((WrR6 (or RedR6 GreenR6) _) 1)))"
  ];
  const badR = xanStAllRejected(badSrcs, 0n);
  const ok = (al_truthy(head(okR)) ? head(badR) : null);
  return xanStReport("r6-soundness-and-regressions", ok, (al_truthy(ok) ? (() => {
    const v = tail(okR);
    return ("defuns=" + String(al_at(v, 0n)) + " specs=" + String(al_at(v, 1n)) + " rejected=" + String(tail(badR)) + "/" + String(xanProperListLen(badSrcs)));
  })() : ((head(okR) === null) ? ("positive suite failed: " + String(tail(okR))) : tail(badR))));
}

/** Verify typed let/let* /par-let bindings (plain, !unique, with-arena, aliased, and module-qualified) and reject invalid let types. */
/** @caps (!io !try) */
function xanStTypedLets() {
  const okSrc = ("(type Pos i64)\n" + "(def (typed-id a) ((x a)) -> a (let (((y a) x)) y))\n" + "(def typed-let-any () -> i64 (let (((unused any) (typed-id 1))) 0))\n" + "(module tm\n" + "  (export wrap-id Box)\n" + "  (struct Box (v i64))\n" + "  (def wrap-id ((n i64 (>= n 0))) -> (i64 (>= result 0))\n" + "    (let (((a i64) n)) a)))\n" + "(module tm2\n" + "  (import tm)\n" + "  (export gid gid-imp)\n" + "  (struct a (x i64))\n" + "  (def (gid a) ((v a)) -> a\n" + "    (let (((y a) v)) y))\n" + "  (def (gid-imp Box) ((v Box)) -> Box\n" + "    (if t (let* (((y Box) v)) y) v)))\n" + "(import tm)\n" + "(import tm2)\n" + "(def typed-let-mod-gen ((n i64)) -> (i64 (= result n))\n" + "  (gid-imp (gid n)))\n" + "(def typed-let-i64 ((n i64 (and (>= n 0) (<= n 1000)))) -> (i64 (>= result 1))\n" + "  (let (((a Pos) (+ n 1)))\n" + "    (let* (((b i64) (+ a 1)))\n" + "      (par-let (((c i64) a) ((d i64) b))\n" + "        (+ (wrap-id c) (- d b))))))\n" + "(def arena-typed-let ((n i64 (and (>= n 1) (<= n 1024)))) -> (i64 (= result n))\n" + "  (with-arena\n" + "    (let* (((v0 !i64-vec) (i64-vec-make n 0))\n" + "           ((v1 !i64-vec) (i64-vec-set v0 0 42)))\n" + "      (i64-vec-len v1))))\n");
  const okR = xanVerifySource(okSrc);
  const badSrcs = [
    "(def f () (let (((x i64) \"bad\")) 0))",
    "(def f () -> i64 (let (((x i64) \"bad\")) 0))",
    "(def f () -> i64 (let* (((x i64) 1) ((x str) x)) 0))",
    "(def f () -> i64 (par-let (((x i64) 1) ((y str) 2)) x))",
    "(def f ((n i64)) -> i64 (let (((x NoSuchType) n)) x))",
    "(def f ((v (vec i64))) -> i64 (let (((x (!vec !vec)) v)) 0))",
    "(def f ((n i64)) -> i64 (let (((x i64 extra) n)) x))"
  ];
  const badR = xanStAllRejected(badSrcs, 0n);
  const ok = (al_truthy(head(okR)) ? head(badR) : null);
  return xanStReport("typed-let-bindings", ok, (al_truthy(ok) ? ("typed let/let*/par-let/!unique/with-arena proved, invalid let types and RHS mismatches rejected=" + String(tail(badR)) + "/" + String(xanProperListLen(badSrcs))) : ((head(okR) === null) ? ("valid typed-let suite failed: " + String(tail(okR))) : tail(badR))));
}

/**
 * Verify Wave-8 verifier bug fixes: unguarded def (values ...), bare lambda params, unannotated lambda returns,
 * effectful typed-let auditing, T7 --equiv-orig (values/tuple/fn/!e), and (? T) cond/and/or narrowing.
 */
/** @caps (!io !try) */
function xanStW8BugFixes() {
  const okSrc = ("(def good-1v ((x i64)) -> (values i64) (requires (< x 100)) (values (+ x 1)))\n" + "(def good-mv ((x i64)) -> (values i64 str) (values x \"ok\"))\n" + "(def good-lam-mv ((v (vec i64))) -> (fn () (values i64 i64)) (lambda () -> (values i64 i64) (values (vec-get-or v 0 0) 0)))\n" + "(def mk-typed () -> (fn (i64) i64) (lambda ((x i64)) -> i64 (if (> x 1152921504606846975) (/ 1 0) (fx+ x 0))))\n" + "(def mk-valid-unann () -> (fn (i64) i64) (lambda ((x i64)) (fx+ x 0)))\n" + "(def eff-shadow () -> i64 !io (let (((lambda (fn (i64) i64)) (lambda ((z i64)) -> i64 z))) (lambda 2)))\n" + "(def f-cond-opt ((x i64)) -> (? i64) (cond ((> x 0) x)))\n" + "(def f-and-val ((x (? i64))) -> bool (and (not (null x)) (> x 0)))\n" + "(def f-or-val ((x (? i64))) -> bool (or (null x) (> x 0)))\n" + "(def f-or-cond ((x (? i64))) -> i64 (if (or (null x) (> x 0)) 1 0))\n" + "(def f-or-else ((x (? i64)) (y (? i64))) -> i64 (if (or (null x) (null y)) 0 (if (and (< x 100) (< y 100) (> x -100) (> y -100)) (+ x y) 0)))\n");
  const okR = xanVerifySource(okSrc);
  const badSrcs = [
    "(def prove-false-1v ((v (vec i64))) -> (values i64) (ensures (<= result 1152921504606846975)) (values (vec-get-or v 0 0)))",
    "(def rec-mv ((n i64) (v (vec i64))) -> (values i64 i64) (requires (>= n 0)) (decreases n) (if (= n 0) (values (vec-get-or v 0 0) 0) (rec-mv (- n 1) v)))",
    "(def bad-def-mv ((v (vec i64))) -> (values i64 str) (values (vec-get-or v 0 0) \"ok\"))",
    "(def mk-bad () -> (fn (i64) i64) (lambda (x) -> i64 (if (> x 1152921504606846975) (/ 1 0) (fx+ x 0))))",
    "(def mk-bad-fx () -> (fn (i64) i64) (lambda (x) -> i64 (fx+ x 0)))",
    "(def mk-bad-tup () -> (fn ((tuple i64 str)) i64) (lambda (tp) -> i64 (if (= (vec-len tp) 2) 0 (/ 1 0))))",
    "(def mk-bad-ret ((v (vec i64))) -> (fn () i64) (lambda () (vec-get-or v 0 0)))",
    "(def mk-bad-ret-mv ((v (vec i64))) -> (fn () (values i64 i64)) (lambda () (values (vec-get-or v 0 0) 0)))",
    "(def eff-bad () -> i64 !io (let (((x i64) (lambda ((v !vec)) -> !vec v))) 0))",
    "(def eff-bad-star () -> i64 !io (let* (((x i64) 1) ((y i64) (lambda ((v !vec)) -> i64 0))) 0))",
    "(def bad-opt-bool ((b (? bool))) -> bool (and (not (null b)) (equal b t)))",
    "(def bad-shadow-null ((x (? i64))) -> bool (let ((null (lambda ((z (? i64))) -> bool nil))) (and (not (null x)) (> x 0))))",
    "(def bad-or-bool ((b (? bool))) -> bool (or (null b) (equal b t)))"
  ];
  const badR = xanStAllRejected(badSrcs, 0n);
  const eq1 = xanVerifyOptEquiv("(def f-val ((n i64)) -> (values i64 str) (values (fx+ n 0) \"ok\"))\n(def f-tup ((n i64)) -> (tuple i64 str) (vec (fx+ n 0) \"ok\"))", "(def f-val ((n i64)) -> (values i64 str) (values n \"ok\"))\n(def f-tup ((n i64)) -> (tuple i64 str) (vec n \"ok\"))");
  const eq2 = xanVerifyOptEquiv("(def lam-f ((n i64)) -> (fn (i64) i64) (lambda ((x i64)) -> i64 (fx+ n 0)))", "(def lam-f ((n i64)) -> (fn (i64) i64) (lambda ((x i64)) -> i64 n))");
  const eq3 = xanVerifyOptEquiv("(def (eff-f !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (fx+ n 0))", "(def (eff-f !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e n)");
  const eqBad1 = xanVerifyOptEquiv("(def f-val ((n i64)) -> (values i64 str) (values (fx+ n 0) \"ok\"))", "(def f-val ((n i64)) -> (values i64 str) (values (fx+ n 1) \"ok\"))");
  const eqBad2 = xanVerifyOptEquiv("(def f-tup ((n i64)) -> (tuple i64 str) (vec (fx+ n 0) \"ok\"))", "(def f-tup ((n i64)) -> (tuple i64 str) (vec n \"bad\"))");
  const eqBad3 = xanVerifyOptEquiv("(def lam-f ((n i64)) -> (fn (i64) i64) (lambda ((x i64)) -> i64 (fx+ n 0)))", "(def lam-f ((n i64)) -> (fn (i64) i64) (lambda ((x i64)) -> i64 (fx+ n 1)))");
  const eqBad4 = xanVerifyOptEquiv("(def (eff-f !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (fx+ n 0))", "(def (eff-f !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (fx+ n 1))");
  const eqBad5 = xanVerifyOptEquiv("(def (eff-imp !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (funcall g (fx+ n 0)))", "(def (eff-imp !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (funcall g n))");
  const eqBad6 = xanVerifyOptEquiv("(type Foo i64)\n(def (f !e) ((n i64)) -> (fn (i64) i64) !e (lambda ((x Foo)) -> i64 0))", "(type Foo any)\n(def (f !e) ((n i64)) -> (fn (i64) i64) !e (lambda ((x Foo)) -> i64 (if (> x 1152921504606846975) (/ 1 0) 0)))");
  const eqOk = (
    al_truthy(head(eq1))
      ? (
        al_truthy(head(eq2))
          ? (
            al_truthy(head(eq3))
              ? (
                al_bool((head(eqBad1) === null)) &&
                (
                  al_bool((head(eqBad2) === null)) &&
                  (
                    al_bool((head(eqBad3) === null)) &&
                    (
                      al_bool((head(eqBad4) === null)) &&
                      (al_bool((head(eqBad5) === null)) && al_bool((head(eqBad6) === null)))
                    )
                  )
                )
              )
              : null
          )
          : null
      )
      : null
  );
  const ok = (al_truthy(head(okR)) ? (al_truthy(head(badR)) ? eqOk : null) : null);
  return xanStReport("w8-bug-fixes", ok, (al_truthy(ok) ? ("positive=ok rejected=" + String(tail(badR)) + "/" + String(xanProperListLen(badSrcs)) + " equiv_valid=3/3 equiv_bad_rejected=6/6") : ((head(okR) === null) ? ("positive suite failed: " + String(tail(okR))) : ((head(badR) === null) ? tail(badR) : ((head(eq1) === null) ? ("eq1 failed: " + String(tail(eq1))) : ((head(eq2) === null) ? ("eq2 failed: " + String(tail(eq2))) : ((head(eq3) === null) ? ("eq3 failed: " + String(tail(eq3))) : "an invalid T7 equivalence was unexpectedly accepted")))))));
}

/** Test 18: Wave-T9A (pid M), (or T1 T2 ...) unions + flow-sensitive narrowing, and &rest (xs (list T)) validation. */
/** @caps (!io !try) */
function xanStT9aUnionsPidRest() {
  const okSrc = ("(type IntPid (pid i64))\n" + "(type (BoxPid m) (pid m))\n" + "(struct Worker (w (pid i64)) (id i64))\n" + "(data Target (TNone) (TWorker (wp (pid i64))))\n" + "(def pid-id ((p (pid i64))) -> IntPid p)\n" + "(def pid-opt ((p (? (pid i64)))) -> (? (pid i64)) (if (null p) nil p))\n" + "(def pid-union-msg ((p (pid (or i64 str)))) -> (pid (or str i64)) p)\n" + "(def pid-list-msg ((p (pid (list i64)))) -> (pid (list i64)) p)\n" + "(def (pid-poly m) ((p (pid m))) -> (BoxPid m) p)\n" + "(def pid-let-bind ((p (pid i64))) -> (pid i64)\n" + "  (let (((q (pid i64)) p))\n" + "    (bind ((r (pid i64)) (n i64)) (values q 1) r)))\n" + "(def pid-lam () -> (fn ((pid i64)) (pid i64))\n" + "  (lambda ((p (pid i64))) -> (pid i64) p))\n" + "(def pid-struct ((p (pid i64))) -> i64\n" + "  (ensures (= result 7))\n" + "  (let ((wk (make-worker p 7))) (worker-id wk)))\n" + "(def pid-data ((tgt Target)) -> i64\n" + "  (match tgt (TNone 0) ((TWorker p) 1)))\n" + "(def pid-narrow ((x (or (pid i64) i64))) -> i64\n" + "  (if (pidp x) 1 (if (and (>= x 0) (< x 100)) (+ x 1) 0)))\n" + "(def pid-opt-narrow ((x (? (pid i64)))) -> i64\n" + "  (if (pidp x) 1 (if (null x) 0 (/ 1 0))))\n" + "(type Atom (or i64 str sym))\n" + "(type (Either a b) (or a b))\n" + "(type (Maybe a) (or a nil))\n" + "(type FlatU (or i64 (or str sym)))\n" + "(type CollI (or i64 i64))\n" + "(type CollInt (or i64 int))\n" + "(struct Cell (v (or i64 str)))\n" + "(data UBox (UVal (v (or i64 str))))\n" + "(def u-from-int ((n i64)) -> (or i64 str) n)\n" + "(def u-from-str ((s str)) -> (or i64 str) s)\n" + "(def u-reorder ((x (or i64 str))) -> (or str i64) x)\n" + "(def u-flat ((x FlatU)) -> Atom x)\n" + "(def u-widen ((x (or i64 str))) -> Atom x)\n" + "(def u-collapse-i ((x CollI) (y CollInt)) -> i64\n" + "  (requires (and (>= x 0) (< x 100) (>= y 0) (< y 100)))\n" + "  (ensures (= result (+ x y)))\n" + "  (+ x y))\n" + "(def u-maybe-opt ((x (Maybe i64))) -> (? i64) x)\n" + "(def u-opt-maybe ((x (? i64))) -> (or nil i64) x)\n" + "(def u-opt-union ((x (or (? i64) str))) -> (? (or i64 str)) x)\n" + "(def u-nil-union ((x (or i64 str nil))) -> (or (? i64) str) x)\n" + "(def u-let-bind ((x (or i64 str))) -> (or i64 str)\n" + "  (let (((y (or i64 str)) x))\n" + "    (bind ((z (or i64 str)) (k i64)) (values y 1) z)))\n" + "(def u-lam () -> (fn ((or i64 str)) i64)\n" + "  (lambda ((x (or i64 str))) -> i64 (if (stringp x) (len x) 0)))\n" + "(def u-struct-data ((x (or i64 str))) -> i64\n" + "  (let ((c (make-cell x)) (b (UVal x)))\n" + "    (match b ((UVal v) 1))))\n" + "(def n-if-num ((x (or i64 str))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (if (numberp x)\n" + "    (if (and (>= x 0) (< x 100)) (+ x 1) 0)\n" + "    (len x)))\n" + "(def n-if-str ((x (or i64 str))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (if (stringp x)\n" + "    (len x)\n" + "    (if (and (>= x 0) (< x 100)) (+ x 1) 0)))\n" + "(def n-if-not ((x (or i64 str))) -> i64\n" + "  (if (not (numberp x)) (len x) (if (and (>= x 0) (< x 100)) (+ x 1) 0)))\n" + "(def n-if-sym ((x (or i64 sym))) -> i64\n" + "  (if (symbolp x)\n" + "    (if (eq x 'ok) 1 2)\n" + "    (if (and (>= x 0) (< x 100)) (+ x 1) 0)))\n" + "(def n-cond-tri ((x Atom)) -> i64\n" + "  (ensures (>= result 0))\n" + "  (cond\n" + "    ((numberp x) (if (and (>= x 0) (< x 100)) (+ x 1) 0))\n" + "    ((stringp x) (len x))\n" + "    ((symbolp x) (if (eq x 'a) 1 2))\n" + "    (t (/ 1 0))))\n" + "(def n-and-chain ((x Atom)) -> bool\n" + "  (and (not (stringp x)) (not (symbolp x)) (> x 0)))\n" + "(def n-or-demorgan ((x Atom)) -> bool\n" + "  (or (stringp x) (symbolp x) (> x 0)))\n" + "(def n-or-not ((x (or i64 str))) -> bool\n" + "  (or (not (numberp x)) (> x 0)))\n" + "(def n-opt-union-null ((x (or i64 str nil))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (if (null x)\n" + "    0\n" + "    (if (numberp x) (if (and (>= x 0) (< x 100)) (+ x 1) 0) (len x))))\n" + "(def n-opt-union-direct ((x (or i64 str nil))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (cond\n" + "    ((numberp x) 1)\n" + "    ((stringp x) (len x))\n" + "    ((null x) 0)\n" + "    (t (/ 1 0))))\n" + "(def n-pair-int ((x (or (pair i64 str) i64))) -> i64\n" + "  (if (pairp x) 1 (if (and (>= x 0) (< x 100)) (+ x 1) 0)))\n" + "(def n-list-str ((x (or (list i64) str))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (if (pairp x) (len x) (if (stringp x) (len x) (len x))))\n" + "(def n-vec-int ((x (or (vec i64) i64))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (if (vecp x) (vec-len x) (if (and (>= x 0) (< x 100)) (+ x 1) 0)))\n" + "(def n-i64vec-int ((x (or i64-vec i64))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (if (i64-vecp x) (i64-vec-len x) (if (and (>= x 0) (< x 100)) (+ x 1) 0)))\n" + "(def n-req-narrow ((x (or i64 str))) -> i64\n" + "  (requires (and (numberp x) (>= x 0) (< x 100)))\n" + "  (ensures (= result (+ x 1)))\n" + "  (+ x 1))\n" + "(def n-either ((x (Either i64 str))) -> i64\n" + "  (if (numberp x) (if (and (>= x 0) (< x 100)) (+ x 1) 0) (len x)))\n" + "(type IntList (list i64))\n" + "(def rest-typed ((tag str) &rest (xs (list i64))) -> i64 !io (print tag) 0)\n" + "(def rest-only (&rest (xs (list str))) -> i64 !io 0)\n" + "(def rest-alias ((a i64) &rest (xs IntList)) -> i64 !io a)\n" + "(def rest-bare-list (&rest (xs list)) -> i64 !io 0)\n" + "(def rest-untyped (a &rest xs) !io a)\n" + "(def rest-lam-eff () -> i64 !io\n" + "  (let ((f (lambda ((a i64) &rest (xs (list str))) -> i64 a))) 0))\n" + "(def rest-syn-or (&rest (xs (or (list i64) (list int)))) -> i64 !io 0)\n" + "(def (pid-eff-or !e) ((p (pid (or (fn (i64) i64 !e) i64)))) -> (pid (or (fn (i64) i64 !e) i64)) !e p)\n" + "(def (list-eff-or !e) ((xs (list (or (fn (i64) i64 !e) i64)))) -> (list (or (fn (i64) i64 !e) i64)) xs)\n" + "(module t9am\n" + "  (export Msg MsgPid MBox handle-msg log-msgs box-or pid-ref-or)\n" + "  (type Msg (or i64 str))\n" + "  (type MsgPid (pid Msg))\n" + "  (struct (MBox a) (v a))\n" + "  (def m-ok () -> bool t)\n" + "  (def box-or ((msg (MBox (or Msg str)))) -> (MBox (or Msg str)) msg)\n" + "  (def pid-ref-or ((p pid)) -> (pid (or (m-ok) (= 1 1))) p)\n" + "  (def handle-msg ((m Msg)) -> i64\n" + "    (ensures (>= result 0))\n" + "    (if (stringp m) (len m) (if (and (>= m 0) (< m 100)) (+ m 1) 0)))\n" + "  (def log-msgs ((p MsgPid) &rest (ms (list Msg))) -> i64 !io 0))\n" + "(import t9am :as m9)\n" + "(def use-m9 ((m m9/Msg) (p m9/MsgPid)) -> i64\n" + "  (ensures (>= result 0))\n" + "  (m9/handle-msg m))\n");
  const okR = xanVerifySource(okSrc);
  const badSrcs = [
    "(def bad ((p (pid))) -> i64 0)",
    "(def bad ((p (pid i64 str))) -> i64 0)",
    "(def bad ((p (pid !vec))) -> i64 0)",
    "(def bad ((p (pid (!vec i64)))) -> i64 0)",
    "(type UV (!vec i64)) (def bad ((p (pid UV))) -> i64 0)",
    "(def bad ((p (pid nil))) -> i64 0)",
    "(def bad ((p (pid (values i64 str)))) -> i64 0)",
    "(def bad ((p (pid i64))) -> (pid str) p)",
    "(def bad ((p (pid i64))) -> i64 (send p 1))",
    "(def bad () -> i64 (recv))",
    "(def bad () -> i64 (recv-timeout 10))",
    "(def bad () -> (pid i64) (self))",
    "(def bad () -> (pid i64) (make-pid 1 2))",
    "(def bad ((p (pid i64))) -> i64 (monitor p))",
    "(def bad () -> i64 (spawn (lambda () 0) nil))",
    "(def bad () -> i64 (recv-match (x x)))",
    "(def bad ((x (or))) -> i64 0)",
    "(def bad ((x (or i64))) -> i64 0)",
    "(def bad ((x (or nil))) -> i64 0)",
    "(def bad ((x (or nil nil))) -> i64 0)",
    "(def bad ((x (or i64 !vec))) -> i64 0)",
    "(def bad ((x (or i64 (!vec i64)))) -> i64 0)",
    "(type UV (!vec i64)) (def bad ((x (or i64 UV))) -> i64 0)",
    "(type UV (!vec i64)) (def bad ((x (or UV UV))) -> i64 0)",
    "(type or i64)",
    "(def bad ((x (or i64 any))) -> (or i64 any) x)",
    "(def bad ((x (or i64 any))) -> i64 (if (numberp x) (fx+ x 0) 0))",
    "(def bad ((x (or i64 (values i64 str)))) -> i64 0)",
    "(def bad () -> (or i64 str) (+ 1152921504606846975 1))",
    "(def bad () -> (or i64 str) nil)",
    "(def bad ((x (or i64 str))) -> i64 (+ x 1))",
    "(def bad ((x (or i64 str))) -> i64 (len x))",
    "(def bad ((x (or i64 str))) -> bool (< x 10))",
    "(def bad ((x (or i64 str))) -> i64 x)",
    "(def bad ((x (or i64 str))) -> bool (if x t nil))",
    "(def bad ((x (or i64 str))) -> bool (equal x 1))",
    "(def bad ((x (or i64 str))) -> i64 (if (numberp x) (len x) 0))",
    "(def bad ((x (or i64 str))) -> i64 (if (stringp x) 0 (len x)))",
    "(def bad ((x (or i64 str sym))) -> i64 (if (stringp x) (len x) (+ x 1)))",
    "(def bad ((x (or (vec i64) (pvec i64)))) -> i64 (if (vecp x) (vec-len x) 0))",
    "(def bad ((x (or (list i64) str))) -> i64 (if (pairp x) 0 (len x)))",
    "(def bad ((x (or bool i64))) -> bool (and (not (numberp x)) (equal x t)))",
    "(def bad ((x (or bool i64))) -> i64 (if (numberp x) (fx+ x 0) 0))",
    "(def bad ((v (vec (or i64 str)))) -> i64 (requires (> (len v) 0)) (let ((x (vec-ref v 0))) (if (symbolp x) (/ 1 0) 0)))",
    "(def bad ((x (or i64 str))) -> bool (let ((numberp (lambda ((z (or i64 str))) -> bool t))) (and (numberp x) (> x 0))))",
    "(def bad ((a i64)) -> i64 (let ((x (= a 0))) (if (symbolp x) (/ 1 0) 0)))",
    "(def bad () -> i64 (if (symbolp t) (/ 1 0) 0))",
    "(def bad () -> bool (ensures (not (symbolp result))) t)",
    "(def bad ((a i64)) -> i64 (bind ((x (or bool i64)) (y i64)) (values (= a 0) 1) (if (symbolp x) (/ 1 0) 0)))",
    "(def bad ((x (or i64 str))) -> i64 (let ((r (or (numberp x) (len x)))) (if (symbolp r) (/ 1 0) 0)))",
    "(def bad ((m (map str (or i64 str)))) -> i64 (let ((v (map-get-or m \"k\" (+ 1152921504606846975 1)))) 0))",
    "(def __xa_recv_mbox_raw () -> i64 0)",
    "(def bad ((a i64) &rest (xs (list i64))) -> i64 a)",
    "(def bad (a &rest xs) a)",
    "(def bad () -> i64 (let ((f (lambda ((a i64) &rest (xs (list i64))) -> i64 a))) 0))",
    "(def bad (a &rest) !io a)",
    "(def bad (a &rest xs ys) !io a)",
    "(def bad (&rest &rest) !io 0)",
    "(def bad ((a i64) &rest (a (list i64))) -> i64 !io a)",
    "(def bad (&rest (xs i64)) -> i64 !io 0)",
    "(def bad (&rest (xs (vec i64))) -> i64 !io 0)",
    "(def bad (&rest (xs (? (list i64)))) -> i64 !io 0)",
    "(def bad (&rest (xs (list !vec))) -> i64 !io 0)",
    "(type UV (!vec i64)) (def bad (&rest (xs (list UV))) -> i64 !io 0)",
    "(def bad () -> i64 !io (let ((f (lambda (&rest (xs i64)) -> i64 0))) 0))",
    "(def bad () -> i64 (let ((&rest 1)) 0))",
    "(def bad () -> i64 (let (((&rest i64) 1)) 0))",
    "(def bad () -> i64 (let* ((&rest 1)) 0))",
    "(def bad () -> i64 (par-let (((&rest i64) 1)) 0))",
    "(module mrest (def bad () -> i64 (let ((&rest 1)) 0)))"
  ];
  const badR = xanStAllRejected(badSrcs, 0n);
  const eq1 = xanVerifyOptEquiv("(def f ((x (or i64 (or str sym)))) -> (or i64 str sym) x)", "(def f ((x (or i64 str sym))) -> (or (or i64 str) sym) x)");
  const eq2 = xanVerifyOptEquiv("(def f ((x (or i64 nil))) -> (or nil i64) (if (null x) nil x))", "(def f ((x (? i64))) -> (? i64) (if (null x) nil x))");
  const eq3 = xanVerifyOptEquiv("(def f ((x (or i64 i64))) -> i64 (requires (and (>= x 0) (< x 100))) (+ x 0))", "(def f ((x i64)) -> i64 (requires (and (>= x 0) (< x 100))) x)");
  const eq4 = xanVerifyOptEquiv("(def f ((x (or i64 str))) -> i64 (if (numberp x) (fx+ x 0) (len x)))", "(def f ((x (or i64 str))) -> i64 (if (stringp x) (len x) x))");
  const eq5 = xanVerifyOptEquiv("(def f ((x (or i64 int))) -> i64 x)", "(def f ((x i64)) -> i64 x)");
  const eqBad1 = xanVerifyOptEquiv("(def f ((x (or i64 str))) -> (or i64 str) x)", "(def f ((x (or i64 sym))) -> (or i64 sym) x)");
  const eqBad2 = xanVerifyOptEquiv("(def f ((x (or i64 str))) -> i64 (if (numberp x) (if (and (>= x 0) (< x 100)) (+ x 0) 0) (len x)))", "(def f ((x (or i64 str))) -> i64 (if (numberp x) (if (and (>= x 0) (< x 100)) (+ x 1) 0) (len x)))");
  const eqBad3 = xanVerifyOptEquiv("(def f ((p (pid i64))) -> (pid i64) p)", "(def f ((p (pid str))) -> (pid str) p)");
  const eqBad4 = xanVerifyOptEquiv("(def f ((xs (list i64))) -> i64 !io 0)", "(def f (&rest (xs (list i64))) -> i64 !io 0)");
  const eqBad5 = xanVerifyOptEquiv("(def f ((a i64)) -> i64 (if (symbolp (= a 0)) 1 0))", "(def f ((a i64)) -> i64 0)");
  const eqOk = (
    al_truthy(head(eq1))
      ? (
        al_truthy(head(eq2))
          ? (
            al_truthy(head(eq3))
              ? (
                al_truthy(head(eq4))
                  ? (
                    al_truthy(head(eq5))
                      ? (
                        al_bool((head(eqBad1) === null)) &&
                        (
                          al_bool((head(eqBad2) === null)) &&
                          (
                            al_bool((head(eqBad3) === null)) &&
                            (al_bool((head(eqBad4) === null)) && al_bool((head(eqBad5) === null)))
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
  );
  const ok = (al_truthy(head(okR)) ? (al_truthy(head(badR)) ? eqOk : null) : null);
  return xanStReport("t9a-unions-pid-rest", ok, (al_truthy(ok) ? ("positive=ok rejected=" + String(tail(badR)) + "/" + String(xanProperListLen(badSrcs)) + " equiv_valid=5/5 equiv_bad_rejected=5/5") : ((head(okR) === null) ? ("positive suite failed: " + String(tail(okR))) : ((head(badR) === null) ? tail(badR) : ((head(eq1) === null) ? ("eq1 failed: " + String(tail(eq1))) : ((head(eq2) === null) ? ("eq2 failed: " + String(tail(eq2))) : ((head(eq3) === null) ? ("eq3 failed: " + String(tail(eq3))) : ((head(eq4) === null) ? ("eq4 failed: " + String(tail(eq4))) : ((head(eq5) === null) ? ("eq5 failed: " + String(tail(eq5))) : "an invalid T9A equivalence was unexpectedly accepted")))))))));
}

/**
 * Test 19: Wave-T9B effect-parameterized struct/data/type headers and length-indexed vectors, proving bounds
 * obligations discharge from the injected length invariant alone and that every unmodelled form fails closed.
 */
/** @caps (!io !try) */
function xanStT9bEffDataAndLenVecs() {
  const okSrc = ("(type (Handler !e) (fn (i64) i64 !e))\n" + "(type Vec4 (i64-vec 4))\n" + "(struct (Router !e) (handler (fn (i64) i64 !e)) (tag i64))\n" + "(struct (Slot a !e) (h (fn (a) a !e)) (n i64))\n" + "(data (Pipe a !e) (PNone) (PStep (f (fn (a) a !e))))\n" + "(def (r-tag !e) ((r (Router !e))) -> i64 (ensures (= result (Router-tag r))) (Router-tag r))\n" + "(def r-tag-io ((r (Router !io))) -> i64 (Router-tag r))\n" + "(def r-tag-pure ((r (Router ()))) -> i64 (Router-tag r))\n" + "(def (r-mk !e) ((h (Handler !e))) -> (Router !e) (make-Router h 7))\n" + "(def (p-mk !e) () -> (Pipe i64 !e) (PNone))\n" + "(def h-io ((h (Handler !io))) -> i64 1)\n" + "(def (read-slot-n !e) ((p (Slot i64 !e))) -> i64 (Slot-n p))\n" + "(def (pipe-tag !e) ((p (Pipe i64 !e))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (match p ((PNone) 0) ((PStep f) 1)))\n" + "(def len-i64 ((v (i64-vec 4))) -> i64 (ensures (= result 4)) (i64-vec-len v))\n" + "(def get-u8 ((v (u8-vec 4))) -> i64\n" + "  (ensures (and (>= result 0) (<= result 255)))\n" + "  (u8-vec-ref v 3))\n" + "(def sum-i32 ((v (i32-vec 2))) -> i64 (+ (i32-vec-ref v 0) (i32-vec-ref v 1)))\n" + "(def third ((v (vec i64 3))) -> i64 (vec-ref v 2))\n" + "(def uniq-len ((v (!i64-vec 8))) -> i64 (ensures (= result 8)) (i64-vec-len v))\n" + "(def uniq-vec ((v (!vec i64 3))) -> i64 (ensures (= result 3)) (vec-len v))\n" + "(def zero-len ((v (i64-vec 0))) -> i64 (ensures (= result 0)) (i64-vec-len v))\n" + "(def big-ok ((v (u8-vec 1048576))) -> i64 (ensures (= result 1048576)) (u8-vec-len v))\n" + "(def alias-len ((v Vec4)) -> i64 (ensures (= result 4)) (i64-vec-len v))\n" + "(def eff-len ((v (i64-vec 4))) -> i64 !io (i64-vec-len v))\n" + "(def mk4 () -> (i64-vec 4) (i64-vec-make 4 0))\n" + "(def chain () -> i64 (ensures (= result 4)) (len-i64 (mk4)))\n" + "(module t9bm\n" + "  (export Gate Gate-tag gate-sum)\n" + "  (struct (Gate !e) (h (fn (i64) i64 !e)) (tag i64))\n" + "  (def gate-sum ((v (u8-vec 2))) -> i64\n" + "    (ensures (>= result 0))\n" + "    (+ (u8-vec-ref v 0) (u8-vec-ref v 1))))\n" + "(import t9bm :as g9)\n" + "(def use-g9 ((v (u8-vec 2))) -> i64 (ensures (>= result 0)) (g9/gate-sum v))\n" + "(def use-gate ((r (g9/Gate !io))) -> i64 (g9/Gate-tag r))\n" + "(struct (Two !a !b) (f (fn (i64) i64 !a)) (g (fn (i64) i64 !b)))\n" + "(def (two-same !a !b) ((x (Two !a !b))) -> (fn (i64) i64 !a) (Two-f x))\n" + "(def two-mk-io ((h (fn (i64) i64 !io))) -> (Router !io) (make-Router h 1))\n" + "(def two-pure ((r (Router ()))) -> (fn (i64) i64) (Router-handler r))\n");
  const okR = xanVerifySource(okSrc);
  const badSrcs = [
    "(struct (S !io) (x i64))",
    "(struct (S !dyn) (x i64))",
    "(data (D !io) (Mk (x i64)))",
    "(type (Tz !io) (fn (i64) i64 !io))",
    "(struct (S !vec) (x i64))",
    "(struct (S !i64-vec) (x i64))",
    "(struct (S !pure) (x i64))",
    "(struct (S !e !e) (x i64))",
    "(struct (S !) (x i64))",
    "(struct (S !e2) (h (fn (i64) i64 !e)))",
    "(data (D !e2) (Mk (f (fn (i64) i64 !e))))",
    "(type (Tz !e2) (fn (i64) i64 !e))",
    "(struct (Router !e) (tag i64)) (def bad ((r (Router i64))) -> i64 (Router-tag r))",
    "(struct (Router !e) (tag i64)) (def bad ((r (Router !vec))) -> i64 (Router-tag r))",
    "(struct (Router !e) (tag i64)) (def bad ((r Router)) -> i64 (Router-tag r))",
    "(struct (Router !e) (tag i64)) (def bad ((r (Router !e !io))) -> i64 7)",
    "(struct (Router !e) (tag i64)) (def bad ((r (Router !e))) -> i64 7)",
    "(struct (Router a) (tag a)) (def bad ((r (Router !io))) -> i64 7)",
    "(struct (S !e) (x i64)) (def bad ((s (S i64))) -> i64 (S-x s))",
    "(type (Handler !e) (fn (i64) i64 !e)) (def bad ((h (Handler i64))) -> i64 7)",
    ("(struct (Two !a !b) (f (fn (i64) i64 !a)) (g (fn (i64) i64 !b)))" + " (def (p !a !b) ((x (Two !b !a))) -> (fn (i64) i64 !a) (Two-f x))"),
    ("(struct (Router !e) (h (fn (i64) i64 !e)) (tag i64))" + " (def (f !e) ((r (Router !io))) -> (fn (i64) i64 !e) (Router-h r))"),
    ("(struct (Router !e) (h (fn (i64) i64 !e)) (tag i64))" + " (def bad ((r (Router !io))) -> (fn (i64) i64) (Router-h r))"),
    ("(struct (Router !e) (h (fn (i64) i64 !e)) (tag i64))" + " (def bad ((h (fn (i64) i64 !io))) -> (Router ()) (make-Router h 1))"),
    ("(struct (Router !e) (h (fn (i64) i64 !e)))" + " (def (c !e) ((s (Router !e)) (x i64)) -> i64 (funcall (Router-h s) x))"),
    ("(struct (Router !e) (tag i64)) (def p ((r (Router ()))) -> i64 (Router-tag r))" + " (def q ((r (Router !io))) -> i64 (p r))"),
    "(def bad ((v (i64-vec -1))) -> i64 0)",
    "(def bad ((v (i64-vec 1048577))) -> i64 0)",
    "(def bad ((v (i64-vec x))) -> i64 0)",
    "(def bad ((v (i64-vec))) -> i64 0)",
    "(def bad ((v (i64-vec 4 4))) -> i64 0)",
    "(def bad ((v (vec i64 -3))) -> i64 0)",
    "(def bad ((v (vec i64 4 4))) -> i64 0)",
    "(def bad ((v (!vec i64 -1))) -> i64 0)",
    "(def bad ((v (!i64-vec -1))) -> i64 0)",
    "(def bad ((v (u8-vec \"4\"))) -> i64 0)",
    "(def bad ((v (pvec i64 3))) -> i64 0)",
    "(def bad ((v (map i64 str 2))) -> i64 0)",
    "(struct S (v (i64-vec -2)))",
    "(def bad ((v (list (i64-vec -1)))) -> i64 0)",
    "(type Vec4 (i64-vec 4)) (def bad ((v (Vec4 3))) -> i64 0)",
    "(struct Holder (v (i64-vec 4)) (k i64))",
    "(data Dv (Mk (v (u8-vec 4))))",
    "(def bad () -> i64 (let (((w (u8-vec 4)) (u8-vec-make 1 0))) 7))",
    "(def bad () -> i64 (let ((g (lambda ((v (i64-vec 4))) -> i64 0))) 0))",
    "(def bad () -> i64 (let ((g (lambda ((v i64)) -> (i64-vec 4) (i64-vec-make 4 0)))) 0))",
    "(def bad ((v (list (i64-vec 4)))) -> i64 0)",
    "(def bad ((v (vec (i64-vec 2) 3))) -> i64 0)",
    "(def bad ((p (pair (i64-vec 4) i64))) -> i64 0)",
    "(def bad ((v (? (i64-vec 4)))) -> i64 0)",
    "(def bad ((v (or (i64-vec 4) str))) -> i64 0)",
    "(def bad (&rest (xs (list (i64-vec 4)))) -> i64 !io 0)",
    "(def bad () -> (values (i64-vec 4) i64) (values (i64-vec-make 4 0) 1))",
    "(type Vec4 (i64-vec 4)) (struct Holder (v Vec4))",
    "(def bad ((v (u8-vec 4))) -> i64 (u8-vec-ref v 4))",
    "(def bad ((v (i32-vec 2))) -> i64 (i32-vec-ref v 2))",
    "(def bad ((v (vec i64 3))) -> i64 (vec-ref v 3))",
    "(def bad ((v (u8-vec 4))) -> i64 (ensures (= result 5)) (u8-vec-len v))",
    "(def bad () -> (i64-vec 4) (i64-vec-make 5 0))",
    "(def g3 ((v (u8-vec 4))) -> i64 (u8-vec-ref v 3)) (def bad ((w u8-vec)) -> i64 (g3 w))",
    "(def g3 ((v (u8-vec 4))) -> i64 (u8-vec-ref v 3)) (def bad ((w (u8-vec 3))) -> i64 (g3 w))",
    "(def bad-f64 ((v (f64-vec 8))) -> (f64-vec 4) v)",
    "(def bad-f32 ((v (f32-vec 8))) -> (f32-vec 4) v)",
    "(def bad ((v (f64-vec 4))) -> (f64-vec 4) v)",
    "(def bad ((v (f32-vec 2))) -> (f32-vec 2) v)",
    "(def bad ((v (f64-vec 4))) -> i64 7)",
    "(def bad ((v (!f64-vec 4))) -> i64 7)",
    "(def bad ((v (!f32-vec 4))) -> i64 7)",
    "(def bad ((v f64-vec)) -> (f64-vec 4) v)",
    "(def bad ((v f32-vec)) -> (f32-vec 4) v)",
    "(type Cells (f64-vec 4)) (def bad ((v Cells)) -> i64 7)",
    "(struct Lanes (v (f64-vec 4)))",
    "(def bad ((v (list (f64-vec 4)))) -> i64 0)",
    "(def bad ((v (f32-vec 4))) -> i64 (ensures (= result 4)) (f32-vec-len v))",
    "(def bad ((v (f64-vec 4))) -> f64 (f64-vec-ref v 0))"
  ];
  const badR = xanStAllRejected(badSrcs, 0n);
  const eq1 = xanVerifyOptEquiv("(def f ((v (i64-vec 4))) -> i64 (+ (i64-vec-len v) 0))", "(def f ((v (i64-vec 4))) -> i64 4)");
  const eq2 = xanVerifyOptEquiv(("(struct (Router !e) (tag i64))" + " (def (f !e) ((r (Router !e)) (x i64)) -> i64" + " (requires (and (>= x 0) (< x 100))) (+ x 0))"), ("(struct (Router !e) (tag i64))" + " (def (f !e) ((r (Router !e)) (x i64)) -> i64" + " (requires (and (>= x 0) (< x 100))) x)"));
  const eq3 = xanVerifyOptEquiv("(def f ((v (vec i64 3))) -> i64 (vec-len v))", "(def f ((v (vec i64 3))) -> i64 3)");
  const eqBad1 = xanVerifyOptEquiv("(def f ((v (i64-vec 4))) -> i64 (i64-vec-len v))", "(def f ((v (i64-vec 4))) -> i64 5)");
  const eqBad2 = xanVerifyOptEquiv("(def f ((v (i64-vec 4))) -> i64 (i64-vec-len v))", "(def f ((v (i64-vec 5))) -> i64 (i64-vec-len v))");
  const eqBad3 = xanVerifyOptEquiv("(def f ((v (u8-vec 4))) -> i64 (u8-vec-ref v 3))", "(def f ((v (u8-vec 4))) -> i64 (u8-vec-ref v 2))");
  const eqBad4 = xanVerifyOptEquiv(("(struct (Router !e) (tag i64))" + " (def f ((r (Router !io)) (x i64)) -> i64" + " (requires (and (>= x 0) (< x 100))) x)"), ("(struct (Router !e) (tag i64))" + " (def f ((r (Router ())) (x i64)) -> i64" + " (requires (and (>= x 0) (< x 100))) x)"));
  const eqOk = (
    al_truthy(head(eq1))
      ? (
        al_truthy(head(eq2))
          ? (
            al_truthy(head(eq3))
              ? (
                al_bool((head(eqBad1) === null)) &&
                (
                  al_bool((head(eqBad2) === null)) &&
                  (al_bool((head(eqBad3) === null)) && al_bool((head(eqBad4) === null)))
                )
              )
              : null
          )
          : null
      )
      : null
  );
  const ok = (al_truthy(head(okR)) ? (al_truthy(head(badR)) ? eqOk : null) : null);
  return xanStReport("t9b-eff-data-and-len-vecs", ok, (al_truthy(ok) ? ("positive=ok rejected=" + String(tail(badR)) + "/" + String(xanProperListLen(badSrcs)) + " equiv_valid=3/3 equiv_bad_rejected=4/4") : ((head(okR) === null) ? ("positive suite failed: " + String(tail(okR))) : ((head(badR) === null) ? tail(badR) : ((head(eq1) === null) ? ("eq1 failed: " + String(tail(eq1))) : ((head(eq2) === null) ? ("eq2 failed: " + String(tail(eq2))) : ((head(eq3) === null) ? ("eq3 failed: " + String(tail(eq3))) : "an invalid T9B equivalence was unexpectedly accepted")))))));
}

/** Run --equiv-orig on each (orig-f . opt-f) pair over shared declarations and count the rejected pairs. */
function xanStEqvRejected(decls, pairs, n) {
  if ((pairs === null)) {
    return n;
  } else {
    const r = xanVerifyOptEquiv((decls + " " + head(head(pairs))), (decls + " " + tail(head(pairs))));
    return xanStEqvRejected(decls, tail(pairs), (al_truthy(head(r)) ? n : al_wrap((n + 1n))));
  }
}

/** Return nil when every (orig-f . opt-f) pair is proved equivalent over shared declarations, else the first failure. */
function xanStEqvFirstFail(decls, pairs) {
  if ((pairs === null)) {
    return null;
  } else {
    const r = xanVerifyOptEquiv((decls + " " + head(head(pairs))), (decls + " " + tail(head(pairs))));
    if (al_truthy(head(r))) {
      return xanStEqvFirstFail(decls, tail(pairs));
    } else {
      return (head(head(pairs)) + ": " + tail(r));
    }
  }
}

/**
 * Test 19 (R17): --equiv-orig trap model. Most bad pairs have equal values on every returning path, yet on a guard-passing
 * forged input (float or BigInt element, forged boxed field, payload-less ADT) exactly one side traps (live-verified at
 * -O1/-O2/GC64K/alien-eval, see tests/regress/sol3_r17_equiv_trap_asym.aln); the last two fail closed by design.
 */
/** @caps !io */
function xanStEquivTrapModel() {
  const decls = ("(data Sm (S0) (S1 (v i64))) (data W (Wr (m Sm))) (struct bx (a i64) (s str)) (struct (G a) (v a) (n i64)) " + "(def id64 ((x i64)) -> i64 x) (def h ((v (vec i64))) -> i64 (let ((e (vec-get-or v 0 0))) (- (+ e 1) e)))");
  const bad = [
    cons(
      "(def f ((v (vec i64))) -> i64 (let ((e (vec-get-or v 0 0))) (- (+ e 1) e)))",
      "(def f ((v (vec i64))) -> i64 (let ((e (vec-get-or v 0 0))) 1))"
    ),
    cons(
      "(def f ((v (vec i64))) -> i64 (let ((e (vec-get-or v 0 0))) (if (> e 1152921504606846975) 1 0)))",
      "(def f ((v (vec i64))) -> i64 (let ((e (vec-get-or v 0 0))) (let ((z (id64 e))) (if (> e 1152921504606846975) 1 0))))"
    ),
    cons("(def f ((p bx)) -> i64 (let ((d (bx-a p))) 0))", "(def f ((p bx)) -> i64 0)"),
    cons("(def f ((m Sm)) -> i64 (match m ((S0) 0) ((S1 q) 0)))", "(def f ((m Sm)) -> i64 0)"),
    cons("(def f ((v (vec i64))) -> i64 (let ((d (h v))) 1))", "(def f ((v (vec i64))) -> i64 1)"),
    cons(
      "(def f ((v (vec i64))) -> i64 (let ((z (+ (vec-get-or v 0 0) (vec-get-or v 1 0)))) 0))",
      "(def f ((v (vec i64))) -> i64 0)"
    ),
    cons(
      "(def f ((v (vec i64))) -> i64 (let ((w (S1 (vec-get-or v 0 0)))) 0))",
      "(def f ((v (vec i64))) -> i64 0)"
    ),
    cons(
      "(def f ((v (vec i64))) -> i64 (let ((w (make-bx (vec-get-or v 0 0) \"s\"))) 0))",
      "(def f ((v (vec i64))) -> i64 0)"
    ),
    cons(
      "(def f ((p bx) (v (vec i64))) -> i64 (let ((q (bx-with-a p (vec-get-or v 0 0)))) 0))",
      "(def f ((p bx) (v (vec i64))) -> i64 0)"
    ),
    cons(
      "(def f ((m Sm)) -> i64 (match m ((S0) 0) ((S1 q) 1)))",
      "(def f ((m Sm)) -> i64 (match m ((S0) 0) (_ 1)))"
    ),
    cons(
      "(def f ((v (vec i64))) -> i64 (let ((e (vec-get-or v 0 0))) (if (= e 0) e 0)))",
      "(def f ((v (vec i64))) -> i64 0)"
    ),
    cons(
      "(def f ((m Sm)) -> i64 (match (Wr m) ((Wr (S1 q)) 1) ((Wr (S0)) 1)))",
      "(def f ((m Sm)) -> i64 1)"
    ),
    cons(
      "(def f ((g (G i64)) (w (vec i64))) -> i64 (let ((q (G-with-v g (vec-get-or w 0 0)))) 0))",
      "(def f ((g (G i64)) (w (vec i64))) -> i64 (let ((q (G-with-n g (vec-get-or w 0 0)))) 0))"
    ),
    cons(
      "(def f ((m Sm)) -> i64 (match m ((S1 q) :when (> q 0) 1) (_ 0)))",
      "(def f ((m Sm)) -> i64 (+ (match m ((S1 q) :when (> q 0) 1) (_ 0)) 0))"
    ),
    cons(
      "(def f ((v (vec i64))) -> (list i64) (list (+ (vec-get-or v 0 0) (vec-get-or v 1 0))))",
      "(def f ((v (vec i64))) -> (list i64) (list (+ (vec-get-or v 1 0) (vec-get-or v 0 0))))"
    )
  ];
  const good = [
    cons(
      "(def f ((v (vec i64)) (p bx) (m Sm)) -> i64 (mod (+ (+ (vec-get-or v 0 0) 1) (+ (bx-a p) (match m ((S0) 0) ((S1 q) 1)))) 100))",
      "(def f ((v (vec i64)) (p bx) (m Sm)) -> i64 (mod (+ (+ 1 (vec-get-or v 0 0)) (+ (+ (bx-a p) 0) (match m ((S0) 0) ((S1 r) 1)))) 100))"
    ),
    cons(
      "(def f ((v (vec i64))) -> i64 (let ((e (vec-get-or v 0 0))) (if (and (< e 5) (> e 0)) (+ e 1) 0)))",
      "(def f ((v (vec i64))) -> i64 (let ((e (vec-get-or v 0 0))) (if (and (> e 0) (< e 5)) (+ 1 e) 0)))"
    ),
    cons(
      "(def f ((v (vec i64))) -> i64 (let ((e (vec-get-or v 0 0))) (if (and (> e 0) (< e 5)) e 0)))",
      "(def f ((v (vec i64))) -> i64 (let ((e (vec-get-or v 0 0))) (if (and (> e 0) (< e 5)) (+ e 0) 0)))"
    ),
    cons("(def f ((v (vec i64))) -> i64 (+ (h v) 0))", "(def f ((v (vec i64))) -> i64 (h v))"),
    cons(
      "(def f ((v (vec i64))) -> Sm (S1 (vec-get-or v 0 0)))",
      "(def f ((v (vec i64))) -> Sm (let ((e (vec-get-or v 0 0))) (S1 e)))"
    ),
    cons(
      "(def f ((v (vec i64)) (p bx)) -> bx (bx-with-a p (vec-get-or v 0 0)))",
      "(def f ((v (vec i64)) (p bx)) -> bx (let ((e (vec-get-or v 0 0))) (bx-with-a p e)))"
    ),
    cons(
      "(def f ((v (vec i64))) -> i64 (let ((z (+ (vec-get-or v 0 0) (vec-get-or v 1 0)))) 0))",
      "(def f ((v (vec i64))) -> i64 (let ((a (vec-get-or v 0 0)) (b (vec-get-or v 1 0))) (let ((z (+ a b))) 0)))"
    ),
    cons(
      "(def f ((v (vec i64))) -> i64 (* 2 (mod (+ (vec-get-or v 0 0) (vec-get-or v 1 0)) 9)))",
      "(def f ((v (vec i64))) -> i64 (let ((m (mod (+ (vec-get-or v 0 0) (vec-get-or v 1 0)) 9))) (+ m m)))"
    ),
    cons(
      "(def f ((x i64)) -> i64 (requires (< x 100)) (match (S1 (+ x 1)) ((S1 q) (+ q 0)) ((S0) 0)))",
      "(def f ((x i64)) -> i64 (requires (< x 100)) (+ (+ x 1) 0))"
    ),
    cons(
      "(def f ((x i64)) -> i64 (requires (< x 100)) (+ (G-v (make-G (+ x 1) 0)) 0))",
      "(def f ((x i64)) -> i64 (requires (< x 100)) (+ x 1))"
    )
  ];
  const rej = xanStEqvRejected(decls, bad, 0n);
  const gfail = xanStEqvFirstFail(decls, good);
  const nbad = xanProperListLen(bad);
  const dupSrcs = [
    "(def f ((s str)) -> i64 (case s (\"abc\" 1) ((\"\" \"abc\") 2) (else 3)))",
    "(def f ((x i64)) -> i64 (case x ((1 2) 7) ((3 2) 8) (else 0)))",
    "(def f ((x i64)) -> i64 (case x ((4 4) 7) (else 0)))",
    "(def f ((y sym)) -> i64 (case y (aa 1) (bb 2) (aa 3) (else 0)))",
    "(def f ((x i64)) -> i64 (if (> x 0) 1 (if (< x 1) 0 (case x ((1 2) 7) ((3 2) 8) (else 0)))))",
    "(def f ((s str)) -> i64 (ensures (or (= result 1) (= 0 (case s (\"k\" 1) ((\"k\") 2) (else 0))))) 1)"
  ];
  const dupR = xanStAllRejected(dupSrcs, 0n);
  const dupOk = head(xanVerifySource("(def f ((s str)) -> i64 (case s (\"abc\" 1) ((\"\" \"k\") 2) (nil 4) (else 3)))"));
  const ok = ((rej === nbad) ? ((gfail === null) ? (al_truthy(head(dupR)) ? dupOk : null) : null) : null);
  return xanStReport("equiv-trap-model", ok, (al_truthy(ok) ? ("same runtime checks proved valid=" + String(xanProperListLen(good)) + "/" + String(xanProperListLen(good)) + " trap-asymmetric/fail-closed rejected=" + String(rej) + "/" + String(nbad) + " dup-case-keys rejected=" + String(tail(dupR)) + "/" + String(xanProperListLen(dupSrcs))) : ((!(gfail === null)) ? ("valid trap-equivalent pair failed: " + gfail) : ((!al_truthy(head(dupR))) ? tail(dupR) : ((!al_truthy(dupOk)) ? "a case with distinct keys was rejected" : ("a trap-asymmetric equivalence was accepted: rejected=" + String(rej) + "/" + String(nbad)))))));
}

/**
 * Test 20 (R17): contracts never run, so a guarded call inside a requires/ensures/decreases predicate on an unvalidated
 * value must not assume its guard. All four bad programs were accepted before, yet `g`/`k` return 0 at runtime despite
 * `(ensures (= result 1))` (live-verified, see tests/regress/sol3_r17_contract_guard_leak.aln); validated uses verify.
 */
/** @caps !io */
function xanStContractGuards() {
  const kRec = ("(def id64 ((x i64)) -> i64 x) " + "(def k ((xs (list i64)) (n i64)) -> i64 (requires (>= n 0)) (decreases n) ");
  const bad = [
    (kRec + "(ensures (= (id64 (list-head-or xs 0)) (id64 (list-head-or xs 0)))) (if (= n 0) 0 (k xs (- n 1)))) " + "(def g ((xs (list i64))) -> i64 (ensures (= result 1)) " + "(let ((d (k xs 0))) (if (<= (+ (list-head-or xs 0) 0) 1152921504606846975) 1 0))))"),
    ("(def id64 ((x i64)) -> i64 x) " + "(def k ((xs (list i64)) (n i64)) -> i64 (requires (and (>= n 0) (> (id64 (list-head-or xs 0)) 0))) " + "(decreases n) (ensures (= result 1)) " + "(if (= n 0) (if (<= (+ (list-head-or xs 0) 0) 1152921504606846975) 1 0) (k xs (- n 1)))) " + "(def g ((xs (list i64))) -> i64 (ensures (= result 1)) (if (> (+ (list-head-or xs 0) 0) 0) (k xs 0) 1))"),
    ("(def gethead ((xs (list i64))) -> i64 (list-head-or xs 0)) " + "(def k ((xs (list i64)) (n i64)) -> i64 (requires (>= n 0)) (decreases n) " + "(ensures (= (gethead xs) (gethead xs))) (if (= n 0) 0 (k xs (- n 1)))) " + "(def g ((xs (list i64))) -> i64 (ensures (= result 1)) " + "(let ((d (k xs 0))) (if (<= (+ (list-head-or xs 0) 0) 1152921504606846975) 1 0))))"),
    ("(def id64 ((x i64)) -> i64 x) " + "(def k ((xs (list i64)) (n i64)) -> i64 (requires (and (>= n 0) (>= (+ (list-head-or xs 0) 0) 0))) " + "(decreases n (id64 (list-head-or xs 0))) (ensures (= result 1)) " + "(if (= n 0) (if (<= (+ (list-head-or xs 0) 0) 1152921504606846975) 1 0) (k xs (- n 1))))")
  ];
  const good = [
    (kRec + "(ensures (= result (id64 n))) (if (= n 0) 0 (+ 1 (k xs (- n 1))))) " + "(def g ((xs (list i64)) (m i64)) -> i64 (requires (and (>= m 0) (<= m 1000))) (ensures (= result m)) (k xs m))"),
    ("(struct bx (a i64) (s str)) (def h ((p bx) (n i64)) -> i64 (requires (>= n 0)) (decreases n) " + "(ensures (>= (bx-a p) (- result 1))) (if (= n 0) (bx-a p) (h p (- n 1)))) " + "(def f ((p bx)) -> i64 (+ (h p 0) 0))")
  ];
  const badR = xanStAllRejected(bad, 0n);
  const goodR = xanStAllRejectedNot(good, 0n);
  const ok = (al_truthy(head(badR)) ? head(goodR) : null);
  return xanStReport("contract-guards-never-run", ok, (al_truthy(ok) ? ("guarded calls on unvalidated values in requires/ensures/decreases rejected=" + String(tail(badR)) + "/" + String(xanProperListLen(bad)) + ", validated uses verified=" + String(xanProperListLen(good)) + "/" + String(xanProperListLen(good))) : ((!al_truthy(head(badR))) ? tail(badR) : ("valid contract suite failed: " + String(tail(goodR))))));
}

/**
 * Return nil when every (src . needle) case is rejected with an error mentioning needle, else the first case that
 * verified or failed for another reason (a fail-closed regression must fail for its intended reason).
 */
function xanStRejectedWhy(cases) {
  if ((cases === null)) {
    return null;
  } else {
    const r = xanVerifySource(head(head(cases)));
    if (al_truthy(head(r))) {
      return ("unexpectedly PASSED: " + head(head(cases)));
    } else if ((!(al_truthy(xanStrContainsP(String(tail(r)), tail(head(cases))))))) {
      return ("rejected for another reason (" + String(tail(r)) + "), expected '" + tail(head(cases)) + "': " + head(head(cases)));
    } else {
      return xanStRejectedWhy(tail(cases));
    }
  }
}

/**
 * Return nil when every (orig opt needle) --equiv-orig case over shared declarations is rejected with an error
 * mentioning needle, else the first pair that was accepted or rejected for another reason.
 */
function xanStEqvRejectedWhy(decls, cases) {
  if ((cases === null)) {
    return null;
  } else {
    const c = head(cases);
    const r = xanVerifyOptEquiv((decls + " " + nth(0n, c)), (decls + " " + nth(1n, c)));
    if (al_truthy(head(r))) {
      return ("trap-asymmetric pair unexpectedly ACCEPTED: " + nth(0n, c));
    } else if ((!(al_truthy(xanStrContainsP(String(tail(r)), nth(2n, c)))))) {
      return ("pair rejected for another reason (" + String(tail(r)) + "), expected '" + nth(2n, c) + "': " + nth(0n, c));
    } else {
      return xanStEqvRejectedWhy(decls, tail(cases));
    }
  }
}

/**
 * Test 21 (rev-1 R29): requires/ensures/decreases/law are never executed, so no runtime guard inside one may be assumed
 * and no trap event logged there may justify a body check. Every bad case verified OK before, yet at runtime returns 0
 * despite `(ensures (= result 1))` on a BigInt head, or has exactly one side trap on a forged input (live-verified at
 * -O1/-O2/GC64K/alien-eval, see tests/regress/sol4_r19_contract_mode.aln); each now fails closed for its intended reason.
 */
/** @caps !io */
function xanStR29ContractMode() {
  const bigOk = "(if (<= (+ (list-head-or xs 0) 0) 1152921504606846975) 1 0)";
  const id64 = "(def id64 ((x i64)) -> i64 x) ";
  const gethead = "(def gethead ((xs (list i64))) -> i64 (list-head-or xs 0)) ";
  const bx = "(struct bx (a i64) (s str)) ";
  const kHd = "(def k ((xs (list i64)) (n i64)) -> i64 (requires (>= n 0)) (decreases n) ";
  const gHd = ("(def g ((xs (list i64))) -> i64 (ensures (= result 1)) (let ((d (k xs 0))) " + bigOk + "))");
  const cg = "Contract calls ";
  const bad = [
    cons(
      (id64 + "(def g ((xs (list i64))) -> i64 (requires (= (id64 (list-head-or xs 0)) " + "(id64 (list-head-or xs 0)))) (ensures (= result 1)) " + bigOk + ")"),
      (cg + "id64")
    ),
    cons(
      (gethead + "(def g ((xs (list i64))) -> i64 (requires (= (gethead xs) (gethead xs))) " + "(ensures (= result 1)) " + bigOk + ")"),
      "requires int operands"
    ),
    cons(
      (gethead + "(def g ((xs (list i64))) -> i64 (requires (>= (gethead xs) 0)) (ensures (= result 1)) " + bigOk + ")"),
      "could not prove ensures in g"
    ),
    cons(
      (bx + kHd + "(ensures (= (bx-a (make-bx (list-head-or xs 0) \"s\")) (bx-a (make-bx (list-head-or xs 0) \"s\")))) " + "(if (= n 0) 0 (k xs (- n 1)))) " + gHd),
      (cg + "make-bx")
    ),
    cons(
      (bx + "(def k ((xs (list i64)) (n i64)) -> i64 (requires (and (>= n 0) (>= (+ (list-head-or xs 0) 0) 0))) " + "(decreases n (bx-a (make-bx (list-head-or xs 0) \"s\"))) (ensures (= result 1)) " + "(if (= n 0) " + bigOk + " (k xs (- n 1))))"),
      (cg + "make-bx")
    ),
    cons(
      (bx + "(def k ((p bx) (xs (list i64)) (n i64)) -> i64 (requires (>= n 0)) (decreases n) " + "(ensures (= (bx-a (bx-with-a p (list-head-or xs 0))) (bx-a (bx-with-a p (list-head-or xs 0))))) " + "(if (= n 0) 0 (k p xs (- n 1)))) " + "(def g ((p bx) (xs (list i64))) -> i64 (ensures (= result 1)) (let ((d (k p xs 0))) " + bigOk + "))"),
      (cg + "bx-with-a")
    ),
    cons(
      (bx + "(def g ((xs (list i64))) -> i64 (requires (= (bx-a (make-bx (list-head-or xs 0) \"s\")) " + "(bx-a (make-bx (list-head-or xs 0) \"s\")))) (ensures (= result 1)) " + bigOk + ")"),
      (cg + "make-bx")
    ),
    cons(
      ("(data Sm (S0) (S1 (v i64))) (def g ((xs (list i64))) -> i64 " + "(requires (let ((w (S1 (list-head-or xs 0)))) (= 1 1))) (ensures (= result 1)) " + bigOk + ")"),
      (cg + "s1")
    ),
    cons(
      (bx + "(def g ((xs (list i64))) -> i64 (requires (let ((w (make-bx (list-head-or xs 0) \"s\"))) (= 1 1))) " + "(ensures (= result 1)) " + bigOk + ")"),
      (cg + "make-bx")
    ),
    cons(
      ("(def f ((v (vec i64)) (n i64)) -> i64 (requires (>= n 0)) (decreases n) " + "(ensures (= result (+ (vec-get-or v 0 0) 0))) (if (= n 0) (vec-get-or v 0 0) (f v (- n 1)))) " + "(def k ((v (vec i64)) (n i64)) -> i64 (requires (and (>= n 0) (= (f v 0) (+ (vec-get-or v 0 0) 0)))) " + "(decreases n) (ensures (= result 1)) " + "(if (= n 0) (if (<= (+ (vec-get-or v 0 0) 0) 1152921504606846975) 1 0) (k v (- n 1)))) " + "(def g ((v (vec i64))) -> i64 (ensures (= result 1)) (k v 0))"),
      "could not prove ensures in k"
    )
  ];
  const good = [
    (id64 + "(def g ((x i64)) -> i64 (requires (> (id64 x) 0)) (ensures (> result 0)) x)"),
    (bx + "(def h ((p bx)) -> i64 (requires (> (bx-a p) 0)) (ensures (> result 0)) (bx-a p)) " + "(def m ((x i64)) -> i64 (requires (and (> x 0) (< x 100))) (ensures (= result (bx-a (make-bx x \"s\")))) x)"),
    ("(def s ((n i64)) -> i64 (requires (and (>= n 0) (<= n 100))) (decreases n) " + "(ensures (and (>= result 0) (<= result n))) (if (= n 0) 0 (+ 1 (s (- n 1))))) " + "(def u ((n i64)) -> i64 (requires (and (>= n 0) (<= n 100))) (ensures (and (= result (s n)) (>= result 0))) (s n))")
  ];
  const eqvDecls = "(struct bx (a i64) (s str))";
  const eqvBad = [
    [
      ("(def f ((v (vec i64))) -> i64 (requires (= (+ (vec-get-or v 0 0) 0) (+ (vec-get-or v 0 0) 0))) " + "(let ((e (vec-get-or v 0 0))) (- (+ e 1) e)))"),
      "(def f ((v (vec i64))) -> i64 (requires (= (+ (vec-get-or v 0 0) 0) (+ (vec-get-or v 0 0) 0))) 1)",
      "runtime check (int)"
    ],
    [
      "(def f ((p bx)) -> i64 (requires (= (+ (bx-a p) 0) (+ (bx-a p) 0))) (let ((d (bx-a p))) 0))",
      "(def f ((p bx)) -> i64 (requires (= (+ (bx-a p) 0) (+ (bx-a p) 0))) 0)",
      "runtime check ((acc"
    ],
    [
      "(def f ((v (vec i64))) -> (fn (i64) i64) (lambda ((x i64)) -> i64 (let ((e (vec-get-or v 0 0))) (- (+ e x) e))))",
      "(def f ((v (vec i64))) -> (fn (i64) i64) (lambda ((x i64)) -> i64 x))",
      "runtime check (int)"
    ],
    [
      "(def f ((v (vec i64))) -> (fn (i64) i64) (lambda ((x i64)) -> i64 x))",
      "(def f ((v (vec i64))) -> (fn (i64) i64) (lambda ((x i64)) -> i64 (let ((e (vec-get-or v 0 0))) (- (+ e x) e))))",
      "runtime check (int)"
    ],
    [
      ("(def f ((v (vec i64))) -> (fn () (values i64 i64)) " + "(lambda () -> (values i64 i64) (let ((e (vec-get-or v 0 0))) (values (- (+ e 1) e) 0))))"),
      "(def f ((v (vec i64))) -> (fn () (values i64 i64)) (lambda () -> (values i64 i64) (values 1 0)))",
      "runtime check (int)"
    ]
  ];
  const eqvGood = [
    cons(
      "(def f ((v (vec i64))) -> i64 (requires (> (+ (vec-get-or v 0 0) 0) 0)) (mod (+ (vec-get-or v 0 0) 1) 10))",
      "(def f ((v (vec i64))) -> i64 (requires (> (+ (vec-get-or v 0 0) 0) 0)) (mod (+ 1 (vec-get-or v 0 0)) 10))"
    ),
    cons(
      "(def f ((v (vec i64))) -> (fn (i64) i64) (lambda ((x i64)) -> i64 (mod (+ (vec-get-or v 0 0) x) 100)))",
      "(def f ((v (vec i64))) -> (fn (i64) i64) (lambda ((x i64)) -> i64 (mod (+ x (vec-get-or v 0 0)) 100)))"
    ),
    cons(
      ("(def f ((v (vec i64))) -> (fn (i64) i64) (let ((e (vec-get-or v 0 0))) (let ((z (+ e 0))) " + "(lambda ((x i64)) -> i64 (mod (+ e x) 100)))))"),
      ("(def f ((v (vec i64))) -> (fn (i64) i64) (let ((e (vec-get-or v 0 0))) (let ((z (+ e 0))) " + "(lambda ((x i64)) -> i64 (mod (+ x z) 100)))))")
    ),
    cons(
      "(def f ((v (vec i64))) -> (fn () (values i64 i64)) (lambda () -> (values i64 i64) (values (vec-get-or v 0 0) 0)))",
      "(def f ((v (vec i64))) -> (fn () (values i64 i64)) (lambda () -> (values i64 i64) (values (vec-get-or v 0 0) (+ 0 0))))"
    )
  ];
  const bfail = xanStRejectedWhy(bad);
  const gr = xanStAllRejectedNot(good, 0n);
  const efail = xanStEqvRejectedWhy(eqvDecls, eqvBad);
  const egfail = xanStEqvFirstFail(eqvDecls, eqvGood);
  const ok = (
    (bfail === null)
      ? (al_truthy(head(gr)) ? (al_bool((efail === null)) && al_bool((egfail === null))) : null)
      : null
  );
  return xanStReport("r29-contract-mode", ok, (al_truthy(ok) ? ("contract-mode leaks rejected=" + String(xanProperListLen(bad)) + "/" + String(xanProperListLen(bad)) + " requires/lambda trap asymmetries rejected=" + String(xanProperListLen(eqvBad)) + "/" + String(xanProperListLen(eqvBad)) + " valid contracts verified=" + String(xanProperListLen(good)) + "/" + String(xanProperListLen(good)) + " valid equivalences proved=" + String(xanProperListLen(eqvGood)) + "/" + String(xanProperListLen(eqvGood))) : ((!(bfail === null)) ? bfail : ((!al_truthy(head(gr))) ? ("valid contract suite failed: " + String(tail(gr))) : ((!(efail === null)) ? efail : ("valid equivalence failed: " + egfail))))));
}

/**
 * MED-1 white-box check: a guarded lambda `(values ...)` slot holding an unvalidated non-int value is re-checked by the
 * slot's return guard, so normal mode logs that trap event (none for a validated slot), check mode demands it from the
 * log (failing closed on an empty one) and an unguarded `(values ...)` rejects the slot. Nil on success, else the failure.
 */
function xanStValuesSlotEvents() {
  const a1 = xanStAllocFresh(xanStInit(), [sym("var"), "s", sym("str")]);
  const sid = head(a1);
  const a2 = xanStAllocFresh(tail(a1), [sym("var"), "w", sym("str")]);
  const wid = head(a2);
  const st = tail(a2);
  const uk = xanUtdKind(sym("str"));
  const rn = xanVcCheckValuesRetRanges([sid, wid], [uk, sym("str")], [sym("str"), sym("str")], true, st, "slot test");
  const evs = (al_truthy(head(rn)) ? xanStEvs(tail(rn)) : null);
  const rc = xanVcCheckValuesRetRanges([sid], [uk], [sym("str")], true, xanStWithEvs(st, null, true), "slot test");
  const ru = xanVcCheckValuesRetRanges([sid], [uk], [sym("str")], null, st, "slot test");
  if ((!al_truthy(head(rn)))) {
    return ("guarded (values str str) slot check failed: " + String(tail(rn)));
  } else if ((!((xanProperListLen(evs) === 1n) &&
    al_equal(al_at(head(evs), 0n), xanEvGuardKind(sym("str"))) &&
    al_equal(al_at(head(evs), 1n), [sid])))) {
    return ("expected exactly one (ret . \"str\") event on the unvalidated slot, got " + String(evs));
  } else if (al_truthy(head(rc))) {
    return "check mode accepted an unjustified guarded (values ...) str slot re-check";
  } else if ((!(al_truthy(xanStrContainsP(String(tail(rc)), "runtime check"))))) {
    return ("check mode rejected the slot for another reason: " + String(tail(rc)));
  } else if (al_truthy(head(ru))) {
    return "an unguarded (values ...) accepted an unvalidated slot";
  } else {
    return null;
  }
}

/**
 * Test 22 (rev-1 R32): four more contract-mode and trap-model gaps, each verified OK before although it is unsound or
 * unguarded at runtime (live-verified at -O1/-O2/GC64K/alien-eval, see tests/regress/sol1_r21_contract_equiv.aln). An
 * opaque multi-value call bound inside a requires leaked its slots' fix61 facts (CRIT-1); dropping a guarded read of a
 * generic struct's concrete field or a (? T)/tuple field left no trap event (CRIT-2); generic struct/ADT constructors
 * and updaters skipped the contract guard check on concrete fields (HIGH-1); a guarded lambda (values ...) slot's
 * non-int re-check logged no trap event (MED-1). Each now fails closed for its intended reason.
 */
/** @caps !io */
function xanStR32ContractEquiv() {
  const bigOk = "(if (<= (+ (vec-get-or v 0 0) 0) 1152921504606846975) 1 0)";
  const mvF = ("(def id64 ((x i64)) -> i64 x) " + "(def f ((v (vec i64)) (n i64)) -> (values i64 i64) (requires (>= n 0)) (decreases n) " + "(if (= n 0) (values (id64 (vec-get-or v 0 0)) 0) (f v (- n 1)))) " + "(def k ((v (vec i64)) (n i64)) -> i64 (requires (and (>= n 0) ");
  const kTl = (")) (decreases n) (ensures (= result 1)) (if (= n 0) " + bigOk + " (k v (- n 1))))");
  const kfail = "could not prove ensures in k";
  const gdecl = "(struct (G a) (v a) (n i64)) (struct (Gs a) (v a) (s str)) (data (D a) (C (x a) (n i64)) (E)) ";
  const cg = "Contract calls ";
  const bad = [
    cons((mvF + "(bind (a b) (f v 0) (= a (+ (vec-get-or v 0 0) 0)))" + kTl), kfail),
    cons((mvF + "(bind (a b) (f v 0) (>= a (+ (vec-get-or v 0 0) 0)))" + kTl), kfail),
    cons((mvF + "(bind ((a i64) (b i64)) (f v 0) (= a (+ (vec-get-or v 0 0) 0)))" + kTl), kfail),
    cons((mvF + "(mv-let (a b) (f v 0) (= a (+ (vec-get-or v 0 0) 0)))" + kTl), kfail),
    cons(
      (gdecl + "(def r ((xs (list i64))) -> i64 (requires (let ((q (make-G 1 (list-head-or xs 0)))) (= 1 1))) 0)"),
      (cg + "make-g ")
    ),
    cons(
      (gdecl + "(def r ((xs (list i64)) (q (G i64))) -> i64 " + "(requires (let ((q2 (G-with-n q (list-head-or xs 0)))) (= 1 1))) 0)"),
      (cg + "g-with-n ")
    ),
    cons(
      (gdecl + "(def r ((xs (list i64))) -> i64 (requires (let ((d (C 1 (list-head-or xs 0)))) (= 1 1))) 0)"),
      (cg + "c ")
    ),
    cons(
      (gdecl + "(def r ((ss (list str))) -> i64 (requires (let ((q (make-Gs 1 (list-head-or ss \"\")))) (= 1 1))) 0)"),
      (cg + "make-gs ")
    ),
    cons(
      (gdecl + "(def r ((xs (list i64)) (n i64)) -> i64 (requires (>= n 0)) (decreases n) " + "(ensures (let ((q (make-G 1 (list-head-or xs 0)))) (= 1 1))) (if (= n 0) 0 (r xs (- n 1))))"),
      (cg + "make-g ")
    )
  ];
  const good = [
    ("(def f ((v (vec i64)) (n i64)) -> (values i64 i64) (requires (>= n 0)) (decreases n) " + "(if (= n 0) (values 1 2) (f v (- n 1)))) " + "(def k ((v (vec i64)) (m i64)) -> i64 (requires (bind (a b) (f v 0) (= a m))) (ensures (= result m)) " + "(bind (a b) (f v 0) a))"),
    (gdecl + "(def r ((xs (list i64)) (m i64) (q (G i64))) -> i64 " + "(requires (let ((p (make-G (list-head-or xs 0) m)) (p2 (G-with-v q (list-head-or xs 0)))) (= 1 1))) 0)"),
    (gdecl + "(def r ((x i64) (q (G i64))) -> i64 (requires (and (> x 0) (< x 100) " + "(let ((p (make-G 1 x)) (p2 (G-with-n q x)) (d (C 2 x))) (= 1 1)))) (ensures (= result (+ x 0))) x)"),
    (gdecl + "(def r ((xs (list i64))) -> (G i64) (make-G 1 (list-head-or xs 0)))")
  ];
  const eqvDecls = ("(struct (G a) (v a) (n i64)) (struct (Gs a) (v a) (s str)) (struct (Gl a) (xs (list a))) " + "(struct mb (o (? i64)) (tp (tuple i64 i64))) (struct (Go a) (o (? a)) (b bool) (w any) (u a))");
  const acc = "runtime check ((acc";
  const eqvBad = [
    ["(def f ((g (G i64))) -> i64 (let ((d (G-n g))) 0))", "(def f ((g (G i64))) -> i64 0)", acc],
    ["(def f ((g (Gs i64))) -> i64 (let ((d (Gs-s g))) 0))", "(def f ((g (Gs i64))) -> i64 0)", acc],
    ["(def f ((g (Gl i64))) -> i64 (let ((d (Gl-xs g))) 0))", "(def f ((g (Gl i64))) -> i64 0)", acc],
    ["(def f ((p mb)) -> i64 (let ((d (mb-o p))) 0))", "(def f ((p mb)) -> i64 0)", acc],
    ["(def f ((p mb)) -> i64 (let ((d (mb-tp p))) 0))", "(def f ((p mb)) -> i64 0)", acc],
    ["(def f ((g (G i64))) -> i64 0)", "(def f ((g (G i64))) -> i64 (let ((d (G-n g))) 0))", acc],
    [
      "(def f ((g (G i64))) -> i64 (let ((d (G-v g))) 0))",
      "(def f ((g (G i64))) -> i64 (let ((d (G-n g))) 0))",
      acc
    ]
  ];
  const eqvGood = [
    cons(
      "(def f ((g (Go i64))) -> i64 (let ((d (Go-o g)) (e (Go-b g)) (w (Go-w g)) (u (Go-u g))) 0))",
      "(def f ((g (Go i64))) -> i64 0)"
    ),
    cons(
      "(def f ((g (G i64))) -> i64 (let ((d (G-n g))) (if (> d 0) 1 0)))",
      "(def f ((g (G i64))) -> i64 (let ((e (G-n g))) (if (> e 0) 1 0)))"
    ),
    cons(
      "(def f ((x i64)) -> i64 (let ((g (make-G 1 x))) (G-n g)))",
      "(def f ((x i64)) -> i64 (G-n (make-G 1 x)))"
    ),
    cons(
      "(def f ((x i64)) -> i64 (requires (< x 100)) (+ (G-v (make-G (+ x 1) 0)) 0))",
      "(def f ((x i64)) -> i64 (requires (< x 100)) (+ x 1))"
    ),
    cons(
      ("(def f ((ss (list str))) -> (fn () (values i64 str)) " + "(lambda () -> (values i64 str) (values 1 (list-head-or ss \"\"))))"),
      ("(def f ((ss (list str))) -> (fn () (values i64 str)) " + "(lambda () -> (values i64 str) (values (+ 0 1) (list-head-or ss \"\"))))")
    )
  ];
  const bfail = xanStRejectedWhy(bad);
  const gr = xanStAllRejectedNot(good, 0n);
  const efail = xanStEqvRejectedWhy(eqvDecls, eqvBad);
  const egfail = xanStEqvFirstFail(eqvDecls, eqvGood);
  const mfail = xanStValuesSlotEvents();
  const ok = (
    (bfail === null)
      ? (
        al_truthy(head(gr))
          ? (al_bool((efail === null)) && (al_bool((egfail === null)) && al_bool((mfail === null))))
          : null
      )
      : null
  );
  return xanStReport("r32-contract-equiv", ok, (al_truthy(ok) ? ("contract-mode leaks rejected=" + String(xanProperListLen(bad)) + "/" + String(xanProperListLen(bad)) + " accessor trap asymmetries rejected=" + String(xanProperListLen(eqvBad)) + "/" + String(xanProperListLen(eqvBad)) + " values-slot guard events=ok valid contracts verified=" + String(xanProperListLen(good)) + "/" + String(xanProperListLen(good)) + " valid equivalences proved=" + String(xanProperListLen(eqvGood)) + "/" + String(xanProperListLen(eqvGood))) : ((!(bfail === null)) ? bfail : ((!al_truthy(head(gr))) ? ("valid contract suite failed: " + String(tail(gr))) : ((!(efail === null)) ? efail : ((!(egfail === null)) ? ("valid equivalence failed: " + egfail) : mfail))))));
}

/**
 * HIGH-2 white-box check: an int-ok fact justifies exactly the read-backs of its constructor argument (the argument term
 * itself, an accessor applied directly to an smake of it, a derivation over such terms), never a term that a requires
 * equality made provably equal to the argument, nor an accessor on a receiver that is not an smake; and a check on such
 * a read-back, which can never trap, is not logged as a trap event. Nil on success, else the failure.
 */
function xanStIntOkReadbacks() {
  const a1 = xanStAllocFresh(xanStInit(), [sym("var"), "x", sym("int")]);
  const xid = head(a1);
  const a2 = xanStAllocFresh(tail(a1), [sym("var"), "e", sym("int")]);
  const eid = head(a2);
  const a3 = xanStAllocFresh(tail(a2), [sym("var"), "p", [sym("struct"), sym("g"), sym("int")]]);
  const pid = head(a3);
  const st0 = xanStAddEvFact(xanStAddTeq(tail(a3), xid, eid), sym("int-ok"), [xid]);
  const cr = xanStIntConst(st0, 0n);
  const sm = xanStApp(tail(cr), "smake:g", cons(sym("smake"), sym("g")), [xid, head(cr)], [sym("struct"), sym("g"), sym("int")]);
  const gv = xanStApp(tail(sm), "sget:g:0", cons(sym("sget"), cons(sym("g"), 0n)), [head(sm)], sym("int"));
  const pv = xanStApp(tail(gv), "sget:g:0", cons(sym("sget"), cons(sym("g"), 0n)), [pid], sym("int"));
  const ur = xanStAllocCached(tail(pv), "utdarith:+:wb", [sym("var"), "__utd_arith", sym("int")]);
  const st = xanStAddEvFact(tail(ur), sym("deriv"), [head(ur), head(gv), xid]);
  const nv = xanStEvent(st, sym("int"), [head(gv)]);
  const ne = xanStEvent(st, sym("int"), [eid]);
  const n0 = xanProperListLen(xanStEvs(st));
  if ((!(al_truthy(xanEvIntKnownP(st, xid))))) {
    return "the validated constructor argument itself is not integer-known";
  } else if ((!(al_truthy(xanEvIntKnownP(st, head(gv)))))) {
    return "an accessor read-back of a fresh smake argument is not integer-known";
  } else if ((!(al_truthy(xanEvIntKnownP(st, head(ur)))))) {
    return "a derivation over read-backs is not integer-known";
  } else if (al_truthy(xanEvIntKnownP(st, eid))) {
    return "a term equal to the argument only through a requires equality is integer-known";
  } else if (al_truthy(xanEvIntKnownP(st, head(pv)))) {
    return "an accessor on a receiver that is not an smake is integer-known";
  } else if ((!(al_truthy(head(nv)) && (xanProperListLen(xanStEvs(tail(nv))) === n0)))) {
    return "a vacuous integer check on a read-back was logged as a trap event";
  } else if ((!(al_truthy(head(ne)) && (xanProperListLen(xanStEvs(tail(ne))) === al_wrap((n0 + 1n)))))) {
    return "a real integer check on an unvalidated term was not logged";
  } else {
    return null;
  }
}

/**
 * LOW-1 white-box check: a guarded lambda forwarding an opaque `(values str i64)` producer re-checks its slots like an
 * explicit `(values ...)` of them: normal mode logs exactly one (ret . "str") event, on the producer's (val-slot 0) term
 * (the term a bind of the producer binds), check mode demands it (failing closed on an empty log, passing on the bind
 * form's log), and an unguarded return rejects the unvalidated slot. Nil on success, else the failure.
 */
function xanStValuesForwardEvents() {
  const a1 = xanStAllocFresh(xanStInit(), [sym("var"), "e", sym("str")]);
  const pr = xanStApp(tail(a1), "fn:mk", cons(sym("fn"), sym("mk")), [head(a1)], [sym("values"), sym("str"), sym("int")]);
  const rid = head(pr);
  const st = tail(pr);
  const rk = [sym("values"), xanUtdKind(sym("str")), sym("int")];
  const retK = [sym("values"), sym("str"), sym("int")];
  const bp = xanVcProjectValSlots(rid, tail(rk), 0n, st, null, null);
  const slot0 = head(al_at(bp, 0n));
  const rn = xanVcCheckRetValue(rid, rk, retK, true, st, "forward test");
  const evs = (al_truthy(head(rn)) ? xanStEvs(tail(rn)) : null);
  const rc = xanVcCheckRetValue(rid, rk, retK, true, xanStWithEvs(st, null, true), "forward test");
  const rb = xanVcCheckValuesRetRanges(al_at(bp, 0n), al_at(bp, 1n), tail(retK), true, al_at(bp, 2n), "bind test");
  const rj = (
    al_truthy(head(rb))
      ? xanVcCheckRetValue(rid, rk, retK, true, xanStWithEvs(tail(rb), xanStEvs(tail(rb)), true), "forward test")
      : rb
  );
  const ru = xanVcCheckRetValue(rid, rk, retK, null, st, "forward test");
  if ((!al_truthy(head(rn)))) {
    return ("guarded forwarding of (values str i64) failed: " + String(tail(rn)));
  } else if ((!((xanProperListLen(evs) === 1n) &&
    al_equal(al_at(head(evs), 0n), xanEvGuardKind(sym("str"))) &&
    al_equal(al_at(head(evs), 1n), [slot0])))) {
    return ("expected exactly one (ret . \"str\") event on the producer's slot-0 term, got " + String(evs));
  } else if (al_truthy(head(rc))) {
    return "check mode accepted an unjustified forwarded slot re-check";
  } else if ((!(al_truthy(xanStrContainsP(String(tail(rc)), "runtime check"))))) {
    return ("check mode rejected the forwarded slot for another reason: " + String(tail(rc)));
  } else if ((!al_truthy(head(rj)))) {
    return ("the bind form's slot event did not justify the forwarded re-check: " + String(tail(rj)));
  } else if (al_truthy(head(ru))) {
    return "an unguarded return accepted a forwarded unvalidated slot";
  } else {
    return null;
  }
}

/**
 * Test 23 (rev-1 R34): three more contract-mode and trap-model gaps, each verified OK before although it is unsound at
 * runtime (live-verified at -O1/-O2/GC64K/alien-eval/a64, see tests/regress/sol4_r22_*.aln). A self-recursive, 5-deep or
 * otherwise opaque call inside a contract kept a validated result kind, so a (? i64) narrowing assumed fix61, a tuple
 * vec-len assumed the length and a guarded callee skipped the contract guard check (CRIT-1); a polymorphic parameter with
 * a concrete outer type, guarded at runtime, skipped that check (HIGH-1); a constructor call on a validated x made every
 * term a requires equality equated with x "integer-known" in --equiv-orig, and a check that merely re-reads x out of such a
 * constructor (it can never trap) counted as a trap event that justified one on such a term (HIGH-2). A guarded lambda
 * forwarding an opaque (values ...) now logs its slot guards like an explicit (values ...) (LOW-1). Each fails closed for
 * its intended reason.
 */
/** @caps !io */
function xanStR34ContractEquiv() {
  const bigOk = "(if (<= (+ (vec-get-or v 0 0) 0) 1152921504606846975) 1 0)";
  const id64 = "(def id64 ((x i64)) -> i64 x) ";
  const frec = (id64 + "(def f ((v (vec i64)) (n i64)) -> (? i64) (requires (>= n 0)) (decreases n) " + "(if (= n 0) (id64 (vec-get-or v 0 0)) (f v (- n 1)))) ");
  const deep = (id64 + "(def d5 ((v (vec i64))) -> (? i64) (id64 (vec-get-or v 0 0))) " + "(def d4 ((v (vec i64))) -> (? i64) (d5 v)) (def d3 ((v (vec i64))) -> (? i64) (d4 v)) " + "(def d2 ((v (vec i64))) -> (? i64) (d3 v)) (def d1 ((v (vec i64))) -> (? i64) (d2 v)) ");
  const kHd = "(def k ((v (vec i64)) (n i64)) -> i64 (requires (and (>= n 0) ";
  const kTl = (")) (decreases n) (ensures (= result 1)) (if (= n 0) " + bigOk + " (k v (- n 1))))");
  const kfail = "could not prove ensures in k";
  const cg = "Contract calls ";
  const pdecl = ("(struct (G a) (v a) (n i64)) (def (h-list a) ((xs (list a))) -> i64 0) " + "(def (h-g a) ((g (G a))) -> i64 0) (def (h-vec a) ((v (vec a))) -> i64 0) " + "(def (h-map k v) ((m (map k v))) -> i64 0) (def (h-pair a b) ((p (pair a b))) -> i64 0) " + "(def (h-fn a b) ((f (fn (a) b))) -> i64 0) (def (h-any a) ((x a)) -> i64 0) ");
  const bad = [
    cons(
      (frec + kHd + "(let ((o (f v 0))) (and (not (null o)) (= o (+ (vec-get-or v 0 0) 0))))" + kTl),
      kfail
    ),
    cons(
      (deep + kHd + "(let ((o (d1 v))) (and (not (null o)) (= o (+ (vec-get-or v 0 0) 0))))" + kTl),
      kfail
    ),
    cons(
      (frec + "(def unwrap0 ((o (? i64))) -> i64 (if (null o) 0 o)) " + kHd + "(= (unwrap0 (f v 0)) (+ (vec-get-or v 0 0) 0))" + kTl),
      "Type mismatch in call to unwrap0"
    ),
    cons(
      (id64 + "(def f ((v (vec i64)) (n i64)) -> (tuple i64 i64) (requires (>= n 0)) (decreases n) " + "(if (= n 0) (vec (id64 (vec-get-or v 0 0)) 0) (f v (- n 1)))) " + "(def k ((v (vec i64)) (w (vec i64)) (n i64)) -> i64 " + "(requires (and (>= n 0) (= (vec-len (f v 0)) (vec-len w)))) (decreases n) (ensures (= result 1)) " + "(if (= n 0) (if (= (vec-len w) 2) 1 0) (k v w (- n 1))))"),
      "vec-len unsupported on type (utd"
    ),
    cons(
      ("(struct bx (a i64) (s str)) " + id64 + "(def f ((v (vec i64)) (n i64)) -> bx (requires (>= n 0)) (decreases n) " + "(if (= n 0) (make-bx (id64 (vec-get-or v 0 0)) \"s\") (f v (- n 1)))) " + "(def use-bx ((p bx)) -> i64 (bx-a p)) " + kHd + "(= (use-bx (f v 0)) (+ (vec-get-or v 0 0) 0))" + kTl),
      (cg + "use-bx ")
    ),
    cons(
      (pdecl + "(def r ((v (vec (list i64)))) -> i64 (requires (= (h-list (vec-get-or v 0 nil)) 0)) 0)"),
      (cg + "h-list ")
    ),
    cons(
      (pdecl + "(def r ((v (vec (G i64)))) -> i64 (requires (= (h-g (vec-get-or v 0 (make-G 1 2))) 0)) 0)"),
      (cg + "h-g ")
    ),
    cons(
      (pdecl + "(def r ((xs (list (vec i64))) (d (vec i64))) -> i64 (requires (= (h-vec (list-head-or xs d)) 0)) 0)"),
      (cg + "h-vec ")
    ),
    cons(
      (pdecl + "(def r ((xs (list (map i64 i64))) (d (map i64 i64))) -> i64 " + "(requires (= (h-map (list-head-or xs d)) 0)) 0)"),
      (cg + "h-map ")
    ),
    cons(
      (pdecl + "(def r ((xs (list (pair i64 i64))) (d (pair i64 i64))) -> i64 " + "(requires (= (h-pair (list-head-or xs d)) 0)) 0)"),
      (cg + "h-pair ")
    ),
    cons(
      (pdecl + "(def r ((xs (list (fn (i64) i64))) (d (fn (i64) i64))) -> i64 " + "(requires (= (h-fn (list-head-or xs d)) 0)) 0)"),
      (cg + "h-fn ")
    )
  ];
  const good = [
    ("(def s ((n i64)) -> i64 (requires (and (>= n 0) (<= n 100))) (decreases n) " + "(ensures (and (>= result 0) (<= result n))) (if (= n 0) 0 (+ 1 (s (- n 1))))) " + "(def u ((n i64)) -> i64 (requires (and (>= n 0) (<= n 100))) (ensures (and (= result (s n)) (>= result 0))) (s n))"),
    ("(def fo ((v (vec i64)) (n i64)) -> (? i64) (requires (>= n 0)) (decreases n) (if (= n 0) nil (fo v (- n 1)))) " + "(def w ((v (vec i64))) -> i64 (requires (null (fo v 0))) (ensures (= result 1)) 1) " + "(def even ((n i64)) -> bool (requires (>= n 0)) (decreases n) (if (= n 0) t (if (= n 1) nil (even (- n 2))))) " + "(def ev2 ((n i64)) -> i64 (requires (and (>= n 0) (even n))) (ensures (>= result 0)) n)"),
    (pdecl + "(def r ((xs (list i64)) (vs (list (vec i64))) (d (vec i64))) -> i64 " + "(requires (and (= (h-any (list-head-or xs 0)) 0) (= (h-list xs) 0) (= (h-vec d) 0))) 0)")
  ];
  const eqvDecls = "(data Sm (S0) (S1 (v i64))) (struct bx (a i64) (s str)) (struct (G a) (v a) (n i64))";
  const rq = "(requires (= x (+ (vec-get-or v 0 0) 0))) ";
  const rqLe = "(requires (and (<= x (+ (vec-get-or v 0 0) 0)) (<= (+ (vec-get-or v 0 0) 0) x))) ";
  const rqM = "(requires (match m ((S1 q) (= q x)) ((S0) nil))) ";
  const fxv = "(def f ((x i64) (v (vec i64))) -> i64 ";
  const rci = "runtime check (int)";
  const eqvBad = [
    [
      (fxv + rq + "(let ((w (S1 x)) (e (vec-get-or v 0 0))) (- (+ e 1) e)))"),
      (fxv + rq + "(let ((w (S1 x))) 1))"),
      rci
    ],
    [
      (fxv + rq + "(let ((w (make-G 1 x))) (vec-get-or v 0 0)))"),
      (fxv + rq + "(let ((w (make-G 1 x))) x))"),
      "runtime check (fix)"
    ],
    [
      (fxv + rqLe + "(let ((w (S1 x)) (e (vec-get-or v 0 0))) (- (+ e 1) e)))"),
      (fxv + rqLe + "(let ((w (S1 x))) 1))"),
      rci
    ],
    [
      (fxv + "(requires (= x (vec-get-or v 0 0))) (let ((w (make-bx x \"s\")) (e (vec-get-or v 0 0))) (- (+ e 1) e)))"),
      (fxv + "(requires (= x (vec-get-or v 0 0))) (let ((w (make-bx x \"s\"))) 1))"),
      rci
    ],
    [
      ("(def f ((x i64) (m Sm)) -> i64 " + rqM + "(let ((w (S1 x))) (match m ((S1 q) (- (+ q 1) q)) ((S0) 1))))"),
      ("(def f ((x i64) (m Sm)) -> i64 " + rqM + "(let ((w (S1 x))) (match m ((S1 q) 1) ((S0) 1))))"),
      rci
    ],
    [
      (fxv + rq + "(let ((e (vec-get-or v 0 0))) (- (+ e 1) e)))"),
      (fxv + rq + "(- (+ (G-v (make-G x 0)) 1) x))"),
      rci
    ],
    [
      (fxv + rq + "(let ((e (vec-get-or v 0 0))) (- (+ e 1) e)))"),
      (fxv + rq + "(match (S1 x) ((S1 q) (- (+ q 1) x)) ((S0) 1)))"),
      rci
    ],
    [(fxv + rq + "(vec-get-or v 0 0))"), (fxv + rq + "(G-v (make-G x 0)))"), "runtime check (fix)"]
  ];
  const eqvGood = [
    cons((fxv + rq + "(match (S1 x) ((S1 q) (+ q 0)) ((S0) 0)))"), (fxv + rq + "x)")),
    cons(
      "(def f ((x i64)) -> i64 (requires (< x 100)) (+ (G-v (make-G x 0)) 0))",
      "(def f ((x i64)) -> i64 (requires (< x 100)) x)"
    ),
    cons(
      "(def f ((x i64)) -> i64 (requires (< x 100)) (+ (G-v (G-with-v (make-G 0 0) x)) 0))",
      "(def f ((x i64)) -> i64 (requires (< x 100)) (let ((w (S1 x))) x))"
    ),
    cons(
      "(def f ((x i64)) -> i64 (requires (< x 100)) (match (S1 x) ((S1 q) (mod (+ q q) 9)) ((S0) 1)))",
      "(def f ((x i64)) -> i64 (requires (< x 100)) (match (S1 x) ((S1 r) (+ (mod (+ r r) 9) 0)) ((S0) 1)))"
    ),
    cons(
      "(def f ((x i64)) -> i64 (requires (< x 100)) (G-v (make-G x 0)))",
      "(def f ((x i64)) -> i64 (requires (< x 100)) x)"
    )
  ];
  const bfail = xanStRejectedWhy(bad);
  const gr = xanStAllRejectedNot(good, 0n);
  const efail = xanStEqvRejectedWhy(eqvDecls, eqvBad);
  const egfail = xanStEqvFirstFail(eqvDecls, eqvGood);
  const ifail = xanStIntOkReadbacks();
  const vfail = xanStValuesForwardEvents();
  const ok = (
    (bfail === null)
      ? (
        al_truthy(head(gr))
          ? (
            al_bool((efail === null)) &&
            (al_bool((egfail === null)) && (al_bool((ifail === null)) && al_bool((vfail === null))))
          )
          : null
      )
      : null
  );
  return xanStReport("r34-contract-equiv", ok, (al_truthy(ok) ? ("contract call/param leaks rejected=" + String(xanProperListLen(bad)) + "/" + String(xanProperListLen(bad)) + " int-ok requires-equality justifications rejected=" + String(xanProperListLen(eqvBad)) + "/" + String(xanProperListLen(eqvBad)) + " int-ok read-backs=ok values-forward slot events=ok" + " valid contracts verified=" + String(xanProperListLen(good)) + "/" + String(xanProperListLen(good)) + " valid equivalences proved=" + String(xanProperListLen(eqvGood)) + "/" + String(xanProperListLen(eqvGood))) : ((!(bfail === null)) ? bfail : ((!al_truthy(head(gr))) ? ("valid contract suite failed: " + String(tail(gr))) : ((!(efail === null)) ? efail : ((!(egfail === null)) ? ("valid equivalence failed: " + egfail) : ((!(ifail === null)) ? ifail : vfail)))))));
}

/**
 * Execute all 24 built-in self-test suites (kernel forgeries, contracts, ADTs, modules, gaps, hardening, equiv, reader, CG,
 * or-hygiene, W2 aliases/poly containers, types-audit soundness, else/or patterns, T7 types/effects, R6, typed lets, W8
 * fixes, T9A unions/pid/&rest, trap model, contract guards, R29 contract-mode exploits, R32 and R34 contract/trap-model gaps, T9B effects & length vecs).
 */
/** @caps (!io !try) */
function xanRunSelfTest() {
  const t0 = sysTimeNs();
  const p1 = xanStKernelForgeries();
  const p2 = xanStContracts();
  const p3 = xanStRecAdt();
  const p4 = xanStModulesLawsParity();
  const p5 = xanStIntGaps();
  const p6 = xanStHardening();
  const p7 = xanStOptEquiv();
  const p8 = xanStReader();
  const p9 = xanStCallGraph();
  const p10 = xanStR5OrHygiene();
  const p11 = xanStW2AliasesPolyContainers();
  const p12 = xanStTypesAuditSoundness();
  const p13 = xanStElseOrPatterns();
  const p14 = xanStT7Types();
  const p15 = xanStR6SoundnessAndRegressions();
  const p16 = xanStTypedLets();
  const p17 = xanStW8BugFixes();
  const p18 = xanStT9aUnionsPidRest();
  const p19 = xanStEquivTrapModel();
  const p20 = xanStContractGuards();
  const p21 = xanStR29ContractMode();
  const p22 = xanStR32ContractEquiv();
  const p23 = xanStR34ContractEquiv();
  const p24 = xanStT9bEffDataAndLenVecs();
  const ok = (
    al_truthy(p1)
      ? (
        al_truthy(p2)
          ? (
            al_truthy(p3)
              ? (
                al_truthy(p4)
                  ? (
                    al_truthy(p5)
                      ? (
                        al_truthy(p6)
                          ? (
                            al_truthy(p7)
                              ? (
                                al_truthy(p8)
                                  ? (
                                    al_truthy(p9)
                                      ? (
                                        al_truthy(p10)
                                          ? (
                                            al_truthy(p11)
                                              ? (
                                                al_truthy(p12)
                                                  ? (
                                                    al_truthy(p13)
                                                      ? (
                                                        al_truthy(p14)
                                                          ? (
                                                            al_truthy(p15)
                                                              ? (
                                                                al_truthy(p16)
                                                                  ? (
                                                                    al_truthy(p17)
                                                                      ? (
                                                                        al_truthy(p18)
                                                                          ? (
                                                                            al_truthy(p19)
                                                                              ? (
                                                                                al_truthy(p20)
                                                                                  ? (al_truthy(p21) ? (al_truthy(p22) ? (al_truthy(p23) ? p24 : null) : null) : null)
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
  const ms = xanFormatMs((sysTimeNs() - t0));
  print(((al_truthy(ok) ? "SELF-TEST ALL PASSED in " : "SELF-TEST FAILED in ") + ms + " ms"));
  if (al_truthy(ok)) {
    return 0n;
  } else {
    return 1n;
  }
}

/**
 * CLI Argument Parsing & Exported Entrypoint
 * Print CLI usage and summary for alien-verify.
 */
/** @caps !io */
function xanPrintHelp() {
  print("Usage: alien-verify --file <path> [--equiv-orig <orig.aln>] [--json] [--stats] | --self-test | --help");
  print("  Pure-Alien certifying formal verifier (0 Lean, 0 Python, 0 libc).");
  print("  Checks purity, caps, types, match exhaustiveness, contracts, termination, laws &");
  print("  optimizer equivalence via an untrusted LIA/CC/poly solver gated by an independent kernel.");
  return 0n;
}

/** Parse CLI flags (--file, --equiv-orig, --json, --stats, --self-test, --help) into an options map. */
/** @param {XanStrList} args @param {ReadonlyMap<string, unknown>} opts @returns {XanResPair} */
function xanParseArgs(args, opts) {
  if ((args === null)) {
    return cons(true, opts);
  } else {
    const a = head(args);
    const rest = tail(args);
    if ((al_equal(a, "--help") || al_equal(a, "-h"))) {
      return xanParseArgs(rest, mapPut(opts, "help", true));
    } else if (al_equal(a, "--self-test")) {
      return xanParseArgs(rest, mapPut(opts, "self-test", true));
    } else if (al_equal(a, "--json")) {
      return xanParseArgs(rest, mapPut(opts, "json", true));
    } else if (al_equal(a, "--stats")) {
      return xanParseArgs(rest, mapPut(opts, "stats", true));
    } else if (al_equal(a, "--file")) {
      if ((rest === null)) {
        return cons(null, "--file requires a path");
      } else {
        return xanParseArgs(tail(rest), mapPut(opts, "file", head(rest)));
      }
    } else if (al_equal(a, "--equiv-orig")) {
      if ((rest === null)) {
        return cons(null, "--equiv-orig requires a path");
      } else {
        return xanParseArgs(tail(rest), mapPut(opts, "equiv-orig", head(rest)));
      }
    } else {
      return xanErrCat("unknown argument: ", a);
    }
  }
}

/** Exported CLI entrypoint dispatching help, self-test, single-file verification, and --equiv-orig equivalence modes. */
/** @caps (!io !fs-ro !try) */
function xaCliMain() {
  const t0 = sysTimeNs();
  const argv = sysArgv();
  const args = ((argv === null) ? null : tail(argv));
  if ((args === null)) {
    return xanPrintHelp();
  } else {
    const pr = xanParseArgs(args, new Map());
    if ((head(pr) === null)) {
      return xanErr(tail(pr));
    } else {
      const opts = tail(pr);
      if (al_truthy(al_map_get_or(opts, "help", null))) {
        return xanPrintHelp();
      } else if (al_truthy(al_map_get_or(opts, "self-test", null))) {
        return xanRunSelfTest();
      } else {
        const fp = al_map_get_or(opts, "file", null);
        const origFp = al_map_get_or(opts, "equiv-orig", null);
        if ((fp === null)) {
          return xanErr("missing --file <path> (or --self-test)");
        } else if ((!al_truthy(xanRegularFileP(fp)))) {
          return xanErr(("input file not found: " + fp));
        } else if (((!(origFp === null)) && (!al_truthy(xanRegularFileP(origFp))))) {
          return xanErr(("original file not found: " + origFp));
        } else if ((!(origFp === null))) {
          const origSrc = readFile(origFp);
          const optSrc = readFile(fp);
          const er = xanVerifyOptEquiv(origSrc, optSrc);
          const ms = xanFormatMs((sysTimeNs() - t0));
          if ((head(er) === null)) {
            if (al_truthy(opts.get("json"))) {
              print(("{\"ok\":false,\"stage\":\"verify-native-equiv\",\"orig\":" + xanJsonStr(origFp) + ",\"file\":" + xanJsonStr(fp) + ",\"error\":" + xanJsonStr(tail(er)) + ",\"ms\":" + ms + "}"));
              return 1n;
            } else {
              return xanErr(tail(er));
            }
          } else {
            const v = tail(er);
            const dcnt = al_at(v, 0n);
            const rwcnt = al_at(v, 1n);
            const vcnt = al_at(v, 2n);
            const ccnt = al_at(v, 3n);
            if (al_truthy(opts.get("json"))) {
              print(("{\"ok\":true,\"stage\":\"verify-native-equiv\",\"orig\":" + xanJsonStr(origFp) + ",\"file\":" + xanJsonStr(fp) + ",\"defuns\":" + String(dcnt) + ",\"rewritten\":" + String(rwcnt) + ",\"vcs\":" + String(vcnt) + ",\"kernel_certs\":" + String(ccnt) + ",\"ms\":" + ms + "}"));
            } else {
              print(("VERIFY-NATIVE-EQUIV OK defuns=" + String(dcnt) + " rewritten=" + String(rwcnt) + " vcs=" + String(vcnt) + " kernel_certs=" + String(ccnt) + " ms=" + ms));
            }
            return 0n;
          }
        } else {
          const src = readFile(fp);
          const vr = xanVerifySource(src);
          const ms = xanFormatMs((sysTimeNs() - t0));
          if ((head(vr) === null)) {
            if (al_truthy(opts.get("json"))) {
              print(("{\"ok\":false,\"stage\":\"verify-native\",\"file\":" + xanJsonStr(fp) + ",\"error\":" + xanJsonStr(tail(vr)) + ",\"ms\":" + ms + "}"));
              return 1n;
            } else {
              return xanErr(tail(vr));
            }
          } else {
            const v = tail(vr);
            const dcnt = al_at(v, 0n);
            const scnt = al_at(v, 1n);
            const lcnt = al_at(v, 2n);
            const vcnt = al_at(v, 3n);
            const ccnt = al_at(v, 4n);
            if (al_truthy(opts.get("json"))) {
              print(("{\"ok\":true,\"stage\":\"verify-native\",\"file\":" + xanJsonStr(fp) + ",\"backend\":\"native\",\"defuns\":" + String(dcnt) + ",\"specs\":" + String(scnt) + ",\"laws\":" + String(lcnt) + ",\"vcs\":" + String(vcnt) + ",\"kernel_certs\":" + String(ccnt) + ",\"ms\":" + ms + "}"));
            } else {
              print(("VERIFY-NATIVE OK defuns=" + String(dcnt) + " specs=" + String(scnt) + " laws=" + String(lcnt) + " vcs=" + String(vcnt) + " kernel_certs=" + String(ccnt) + " ms=" + ms));
            }
            return 0n;
          }
        }
      }
    }
  }
}

