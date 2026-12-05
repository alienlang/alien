// [Alien pure view (ts) | 306 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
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
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_vec_get_or(v: any, i: any, d: any): any { // negative i counts from the end; out of range returns default
  if (!Array.isArray(v)) throw new TypeError("vec-get-or: expected vec");
  const idx = al_idx(i);
  const k = idx < 0 ? v.length + idx : idx;
  return (k >= 0 && k < v.length) ? v[k] : d;
}
function al_list_head_or(xs: any, d: any): any { // head of list or default
  if (xs === null || xs === undefined) return d;
  if (!Array.isArray(xs)) throw new TypeError("list-head-or: expected list");
  return xs.length === 0 ? d : xs[0];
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

/** Build 2-space indentation strings in 8-space chunks for C++20 nesting depths beyond the fast-path cache. */
export function xarCppSpacesLoop(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return bytesConcat(acc);
  } else if ((n >= 4n)) {
    return xarCppSpacesLoop(al_wrap((n - 4n)), cons("        ", acc));
  } else {
    return xarCppSpacesLoop(al_wrap((n - 1n)), cons("  ", acc));
  }
}

/** Return 2-space indentation for a C++20 nesting level, fast-pathing depths 0..8. */
export function xarCppIndent(lvl: unknown): unknown {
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
    case 7n:
    {
      return "              ";
    }
    case 8n:
    {
      return "                ";
    }
    default:
    {
      return xarCppSpacesLoop(lvl, null);
    }
  }
}

/** Format a byte as a 3-digit C++ octal escape `\NNN` (immune to greedy hex-escape continuation). */
export function xarCppOctByte(cc: unknown): unknown {
  return ("\\" + bytesByte(al_wrap((48n + ((cc >> 6n) & 7n)))) + bytesByte(al_wrap((48n + ((cc >> 3n) & 7n)))) + bytesByte(al_wrap((48n + (cc & 7n)))));
}

/** Map ASCII control characters, quotes, and backslashes to canonical C++ string escapes. */
export function xarCppEscAscii(cc: unknown): unknown {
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
      return xarCppOctByte(cc);
    }
  }
}

/** Check whether byte sequence at `i` in `s` is a UTF-8 bidirectional control character (`-Wbidi-chars`). */
export function xarCppBidiLen(s: unknown, i: unknown, n: unknown): unknown {
  const c0 = al_at(s, i);
  if (((c0 === 216n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 156n))) {
    return 2n;
  } else if (((c0 === 226n) && (al_wrap((i + 2n)) < n))) {
    const c1 = al_at(s, al_wrap((i + 1n)));
    const c2 = al_at(s, al_wrap((i + 2n)));
    if (((c1 === 128n) && ((c2 === 142n) || (c2 === 143n) || ((c2 >= 170n) && (c2 <= 174n))))) {
      return 3n;
    } else if (((c1 === 129n) && (c2 >= 166n) && (c2 <= 169n))) {
      return 3n;
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/** Format `k` consecutive raw bytes starting at `i` as 3-digit C++ octal escapes (used for UTF-8 bidi chars). */
export function xarCppOctSpan(s: unknown, i: unknown, k: unknown, acc: unknown): unknown {
  if ((k <= 0n)) {
    return bytesConcat(reverse(acc));
  } else {
    return xarCppOctSpan(s, al_wrap((i + 1n)), al_wrap((k - 1n)), cons(xarCppOctByte(al_at(s, i)), acc));
  }
}

/** Tail-recursively escape a byte string into a lossless C++20 double-quoted literal, escaping `??` and bidi chars and tracking embedded NUL bytes. */
export function xarCppEscapeStrLoop(s: unknown, i: unknown, n: unknown, seg: unknown, acc: unknown, hasNul: unknown): unknown {
  if ((i >= n)) {
    const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
    const lit = bytesConcat(cons("\"", reverse(cons("\"", acc2))));
    if (al_truthy(hasNul)) {
      return ("std::string(" + lit + ", " + al_str(n) + ")");
    } else {
      return lit;
    }
  } else {
    const cc = al_at(s, i);
    if ((cc < 128n)) {
      if (((cc === 34n) || (cc === 92n) || (cc < 32n) || (cc === 127n))) {
        const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
        return xarCppEscapeStrLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(xarCppEscAscii(cc), acc2), (al_truthy(hasNul) ? hasNul : al_bool((cc === 0n))));
      } else if (((cc === 63n) && (i > 0n) && (al_at(s, al_wrap((i - 1n))) === 63n))) {
        const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
        return xarCppEscapeStrLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons("\\?", acc2), hasNul);
      } else {
        return xarCppEscapeStrLoop(s, al_wrap((i + 1n)), n, seg, acc, hasNul);
      }
    } else {
      const bk = xarCppBidiLen(s, i, n);
      if ((bk > 0n)) {
        const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
        return xarCppEscapeStrLoop(s, al_wrap((i + bk)), n, al_wrap((i + bk)), cons(xarCppOctSpan(s, i, bk, null), acc2), hasNul);
      } else {
        const k = xarUtf8SeqLen(s, i, n);
        if ((k > 0n)) {
          return xarCppEscapeStrLoop(s, al_wrap((i + k)), n, seg, acc, hasNul);
        } else {
          const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
          return xarCppEscapeStrLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(xarCppOctByte(cc), acc2), hasNul);
        }
      }
    }
  }
}

/** Wrap a byte string in a lossless C++20 string literal (`std::string("...", len)` when NUL is present). */
export function xarCppEscapeStr(s: unknown): unknown {
  return xarCppEscapeStrLoop(s, 0n, al_len(s), 0n, null, null);
}

/** Test whether `s` ends with `\` optionally followed by horizontal spaces/tabs (C++20 Phase-2 line splice trigger). */
export function xarCppEndsWithBsP(s: unknown, i: unknown): unknown {
  if ((i < 0n)) {
    return null;
  } else if (al_truthy((() => {
    const c = al_at(s, i);
    return (
      al_bool((c === 32n)) ||
      (al_bool((c === 9n)) || (al_bool((c === 11n)) || al_bool((c === 12n))))
    );
  })())) {
    return xarCppEndsWithBsP(s, al_wrap((i - 1n)));
  } else {
    return al_bool((al_at(s, i) === 92n));
  }
}

/** Sanitize C++20 comment text: strip line breaks/NUL/bad UTF-8/bidi chars, break `??` trigraphs and block delimiters. */
export function xarCppSanitizeCommentLoop(s: unknown, i: unknown, n: unknown, seg: unknown, isBlock: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    const out = (
      ((acc === null) && (seg === 0n))
        ? s
        : bytesConcat(reverse(((i > seg) ? cons(al_sub(s, seg, i), acc) : acc)))
    );
    if (((!al_truthy(isBlock)) && al_truthy(xarCppEndsWithBsP(out, al_wrap((al_len(out) - 1n)))))) {
      return (out + " //");
    } else {
      return out;
    }
  } else {
    const cc = al_at(s, i);
    if ((cc === 0n)) {
      const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
      return xarCppSanitizeCommentLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), isBlock, cons("?", acc2));
    } else if (((cc === 10n) || (cc === 13n))) {
      const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
      return xarCppSanitizeCommentLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), isBlock, cons(" ", acc2));
    } else if (((cc === 63n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 63n))) {
      const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
      return xarCppSanitizeCommentLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), isBlock, cons("? ", acc2));
    } else if ((al_truthy(isBlock) &&
      (cc === 42n) &&
      (al_wrap((i + 1n)) < n) &&
      (al_at(s, al_wrap((i + 1n))) === 47n))) {
      const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
      return xarCppSanitizeCommentLoop(s, al_wrap((i + 2n)), n, al_wrap((i + 2n)), isBlock, cons("* /", acc2));
    } else if ((al_truthy(isBlock) &&
      (cc === 47n) &&
      (al_wrap((i + 1n)) < n) &&
      (al_at(s, al_wrap((i + 1n))) === 42n))) {
      const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
      return xarCppSanitizeCommentLoop(s, al_wrap((i + 2n)), n, al_wrap((i + 2n)), isBlock, cons("/ *", acc2));
    } else if (((cc === 226n) &&
      (al_wrap((i + 2n)) < n) &&
      (al_at(s, al_wrap((i + 1n))) === 128n) &&
      ((al_at(s, al_wrap((i + 2n))) === 168n) || (al_at(s, al_wrap((i + 2n))) === 169n)))) {
      const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
      return xarCppSanitizeCommentLoop(s, al_wrap((i + 3n)), n, al_wrap((i + 3n)), isBlock, cons(" ", acc2));
    } else if ((cc >= 128n)) {
      const bk = xarCppBidiLen(s, i, n);
      if ((bk > 0n)) {
        const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
        return xarCppSanitizeCommentLoop(s, al_wrap((i + bk)), n, al_wrap((i + bk)), isBlock, cons("?", acc2));
      } else {
        const k = xarUtf8SeqLen(s, i, n);
        if ((k > 0n)) {
          return xarCppSanitizeCommentLoop(s, al_wrap((i + k)), n, seg, isBlock, acc);
        } else {
          const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
          return xarCppSanitizeCommentLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), isBlock, cons("?", acc2));
        }
      }
    } else {
      return xarCppSanitizeCommentLoop(s, al_wrap((i + 1n)), n, seg, isBlock, acc);
    }
  }
}

/** Make arbitrary text safe inside a C++20 single-line or block comment, preventing Phase-2 `\` line splicing and `-Werror` warnings. */
export function xarCppSanitizeComment(s: unknown, isBlock: unknown): unknown {
  return xarCppSanitizeCommentLoop(s, 0n, al_len(s), 0n, isBlock, null);
}

/** Format sanitized docblock lines with `/// ` prefixes for C++20 while neutralizing trailing `\` splices, trigraphs, and bidi chars. */
export function xarCppRenderDocPrefixLoop(lines: unknown, acc: unknown): unknown {
  if ((lines === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const clean = xarCppSanitizeComment(head(lines), null);
    const ln = (al_truthy(xarDocBlankLineP(clean)) ? "///\n" : ("/// " + clean + "\n"));
    return xarCppRenderDocPrefixLoop(tail(lines), cons(ln, acc));
  }
}

/** Look up and render the scanned C++20 `///` docblock for an indexed declaration when present. */
export function xarCppRenderDocblockFor(f: unknown, docmap: unknown, docPfx: unknown, idx: unknown): unknown {
  if (((docmap === null) || (al_len(docPfx) === 0n) || (!al_truthy(xarDocblockFormP(f))))) {
    return "";
  } else {
    const lines = docmap.get((docPfx + al_str(idx)));
    if ((lines === null)) {
      return "";
    } else {
      return xarCppRenderDocPrefixLoop(lines, null);
    }
  }
}

/** Format a C++20 `--annotate` line comment safely neutralized against Phase-2 `\` line splicing and `-Werror` warnings. */
export function xarCppAnnotateLine(form: unknown): unknown {
  const raw = formatSexp(form);
  const cmp = xarCompactStrLoop(raw, 0n, al_len(raw), 0n, null, null);
  return ("// Alien: " + xarCppSanitizeComment(cmp, null) + "\n");
}

/** Replace raw NUL and invalid UTF-8 bytes outside string literals with `?` so g++ accepts all comments cleanly. */
export function xarCppFixUtf8(s: unknown): unknown {
  return xarGoFixUtf8(s);
}

/** Return the set of C++20 reserved keywords, alternative operator tokens, prelude/std names, and standard C macros that identifiers must avoid. */
export function xarCppKwMap(): ReadonlyMap<unknown, unknown> {
  return xarListToSet(
    [
      "alignas",
      "alignof",
      "and",
      "and_eq",
      "asm",
      "auto",
      "bitand",
      "bitor",
      "bool",
      "break",
      "case",
      "catch",
      "char",
      "char8_t",
      "char16_t",
      "char32_t",
      "class",
      "compl",
      "concept",
      "const",
      "consteval",
      "constexpr",
      "constinit",
      "const_cast",
      "continue",
      "co_await",
      "co_return",
      "co_yield",
      "decltype",
      "default",
      "delete",
      "do",
      "double",
      "dynamic_cast",
      "else",
      "enum",
      "explicit",
      "export",
      "extern",
      "false",
      "final",
      "float",
      "for",
      "friend",
      "goto",
      "if",
      "import",
      "inline",
      "int",
      "long",
      "module",
      "mutable",
      "namespace",
      "new",
      "noexcept",
      "not",
      "not_eq",
      "nullptr",
      "operator",
      "or",
      "or_eq",
      "override",
      "private",
      "protected",
      "public",
      "register",
      "reinterpret_cast",
      "requires",
      "return",
      "short",
      "signed",
      "sizeof",
      "static",
      "static_assert",
      "static_cast",
      "struct",
      "switch",
      "template",
      "this",
      "thread_local",
      "throw",
      "true",
      "try",
      "typedef",
      "typeid",
      "typename",
      "union",
      "unsigned",
      "using",
      "virtual",
      "void",
      "volatile",
      "wchar_t",
      "while",
      "xor",
      "xor_eq",
      "main",
      "std",
      "AlVal",
      "AlSym",
      "AlPid",
      "AlPair",
      "AlMap",
      "AlBox",
      "errno",
      "NULL",
      "EOF",
      "stdin",
      "stdout",
      "stderr",
      "INT8_MIN",
      "INT8_MAX",
      "UINT8_MAX",
      "INT16_MIN",
      "INT16_MAX",
      "UINT16_MAX",
      "INT32_MIN",
      "INT32_MAX",
      "UINT32_MAX",
      "INT64_MIN",
      "INT64_MAX",
      "UINT64_MAX",
      "INT64_C",
      "UINT64_C",
      "SIZE_MAX",
      "PTRDIFF_MIN",
      "PTRDIFF_MAX",
      "INTPTR_MIN",
      "INTPTR_MAX",
      "UINTPTR_MAX",
      "NAN",
      "INFINITY",
      "HUGE_VAL",
      "linux",
      "unix",
      "major",
      "minor",
      "assert",
      "offsetof",
      "exp"
    ]
  );
}

/** List all `al_*` and `sexp` C++20 runtime helper functions emitted selectively on demand. */
export function xarCppHelperNames(): XarStrlist {
  return [
    "sexp",
    "al_sym",
    "al_list",
    "al_is_null",
    "al_list_empty",
    "al_truthy",
    "al_and",
    "al_or",
    "al_if",
    "al_first_val",
    "al_unbox",
    "al_div",
    "al_mod",
    "al_shl",
    "al_shr",
    "al_fx_add",
    "al_fx_sub",
    "al_fx_mul",
    "al_fx_div",
    "al_fx_neg",
    "al_neg",
    "al_eq",
    "al_equal",
    "al_cons",
    "al_head",
    "al_tail",
    "al_list_head_or",
    "al_is_pair",
    "al_is_vec",
    "al_is_sym",
    "al_is_str",
    "al_is_int",
    "al_is_f64",
    "al_is_map",
    "al_is_list",
    "al_is_future",
    "al_is_pid",
    "al_is_fn",
    "al_at",
    "al_at_c",
    "al_nth",
    "al_vec_ref",
    "al_vec_get_or",
    "al_vec_from_list",
    "al_vec_sum",
    "al_i64_vec_from_list",
    "al_f64_vec_from_list",
    "al_f32_vec_from_list",
    "al_i32_vec_from_list",
    "al_u8_vec_from_list",
    "al_vec_set",
    "al_vec_push",
    "al_vec_dot",
    "al_vec_make",
    "al_i32_vec_make",
    "al_i64_vec_make",
    "al_f64_vec_make",
    "al_f32_vec_make",
    "al_u8_vec_make",
    "al_u8_vec_find",
    "al_append",
    "al_member",
    "al_assoc",
    "al_len",
    "al_sub",
    "al_int",
    "al_f64",
    "al_str",
    "al_cat",
    "al_get",
    "al_map_get_or",
    "al_put",
    "al_has",
    "al_del",
    "al_map_keys",
    "al_map_vals",
    "al_apply",
    "al_assert",
    "al_error",
    "al_big_int",
    "al_nan",
    "al_inf",
    "al_catch_return",
    "al_return_val",
    "al_future",
    "al_force",
    "al_recv",
    "al_recv_timeout",
    "al_quasiquote",
    "al_unquote",
    "al_unquote_splice",
    "al_values",
    "al_reverse",
    "al_format_sexp",
    "al_string_join",
    "al_string_downcase",
    "al_string_find",
    "al_string_eq_at",
    "al_string_ref",
    "al_print",
    "al_get_if",
    "al_is",
    "al_narrow",
    "al_sha256",
    "al_hmac_sha256",
    "al_bytes_concat",
    "al_bytes_byte",
    "al_bytes_find_byte",
    "al_bytes_skip_ws",
    "al_bytes_scan_atom",
    "al_bytes_u32_at",
    "al_bytes_u32",
    "al_bytes_u64",
    "al_bytes_u16",
    "al_bytes_i64",
    "al_bytes_write_file",
    "al_bytes_read_file",
    "al_try",
    "al_parse_lisp",
    "al_try_parse_lisp",
    "al_read_file",
    "al_write_file",
    "al_write_stdout",
    "al_write_stderr",
    "al_print_err",
    "al_sys_exec",
    "al_sys_time_ns",
    "al_sys_stat",
    "al_sys_argv",
    "al_sys_env",
    "al_sys_mkdir",
    "al_sys_unlink",
    "al_sys_rmdir",
    "al_sys_exit",
    "al_sys_getpid",
    "al_sys_sleep_ms",
    "al_self",
    "al_make_pid",
    "al_spawn",
    "al_send",
    "al_monitor",
    "al_node_listen",
    "al_node_connect",
    "al_node_send",
    "al_pmap",
    "al_pfold",
    "al_abs",
    "al_min",
    "al_max",
    "al_sqrt",
    "al_floor",
    "al_ceil",
    "al_round",
    "al_jit_call"
  ];
}

/** Return C++20 standard types, prelude types, and runtime helper names that user definitions must not shadow. */
export function xarCppInternalNames(): XarStrset {
  return xarListToSet(
    xarAppendFast(
      [
        "AlVal",
        "AlSym",
        "AlPid",
        "AlPair",
        "AlMap",
        "AlBox",
        "std",
        "main",
        "int8_t",
        "int16_t",
        "int32_t",
        "int64_t",
        "uint8_t",
        "uint16_t",
        "uint32_t",
        "uint64_t",
        "size_t",
        "ptrdiff_t",
        "nullptr_t"
      ],
      xarCppHelperNames()
    )
  );
}

/** Check whether every byte of a C++ identifier candidate is `_` so non-wildcard symbols never collapse to `_`. */
export function xarCppAllUnderP(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else if ((al_at(s, i) === 95n)) {
    return xarCppAllUnderP(s, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/** Eliminate reserved `__` double-underscore sequences inside a C++20 identifier candidate (`[lex.name]`). */
export function xarCppNoDunderLoop(s: unknown, i: unknown, n: unknown, seg: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    if (((acc === null) && (seg === 0n))) {
      return s;
    } else {
      return bytesConcat(reverse(((i > seg) ? cons(al_sub(s, seg, i), acc) : acc)));
    }
  } else if (((al_at(s, i) === 95n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 95n))) {
    const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
    return xarCppNoDunderLoop(s, al_wrap((i + 2n)), n, al_wrap((i + 2n)), cons("_x_", acc2));
  } else {
    return xarCppNoDunderLoop(s, al_wrap((i + 1n)), n, seg, acc);
  }
}

/** Ensure a C++ identifier is non-empty, avoids reserved `__` / `_[A-Z]` / leading digits, and avoids C++ keywords and C macros. */
export function xarCppFixHead(s: unknown, kw: unknown): unknown {
  const s0 = (((al_len(s) === 0n) || al_truthy(xarCppAllUnderP(s, 0n, al_len(s)))) ? "v_" : s);
  const s1 = ((stringFind(s0, "__", 0n) >= 0n) ? xarCppNoDunderLoop(s0, 0n, al_len(s0), 0n, null) : s0);
  const c0 = al_at(s1, 0n);
  const s2 = (((c0 >= 48n) && (c0 <= 57n)) ? ("v_" + s1) : (((c0 === 95n) &&
    (al_len(s1) > 1n) &&
    al_truthy((() => {
      const c1 = al_at(s1, 1n);
      return (al_bool((c1 >= 65n)) && al_bool((c1 <= 90n)));
    })())) ? ("v" + s1) : s1));
  if (kw.has(s2)) {
    return (s2 + "_");
  } else {
    return s2;
  }
}

/** Sanitize each dot-separated segment of an Alien module path for C++20 `::` namespace formatting. */
export function xarCppFmtModSegs(segs: unknown, kw: unknown, acc: unknown): unknown {
  if ((segs === null)) {
    return reverse(acc);
  } else {
    return xarCppFmtModSegs(tail(segs), kw, cons(xarCppSanitizeIdent(head(segs), kw), acc));
  }
}

/** Format a dotted Alien module path as a `::`-joined C++20 nested namespace path. */
export function xarCppFmtModPath(modraw: unknown, kw: unknown): unknown {
  const segs = xarSplitDotLoop(modraw, 0n, al_len(modraw), 0n, null);
  const fsegs = xarCppFmtModSegs(segs, kw, null);
  return stringJoin(fsegs, "::");
}

/** Compute the base snake_case C++ identifier for a raw symbol, preserving qualified `mod/member` as `mod::member`. */
export function xarCppSanitizeIdentBase(raw: unknown, kw: unknown): unknown {
  if (al_equal(raw, "_")) {
    return "_";
  } else {
    const n = al_len(raw);
    const sl = (
      (al_equal(raw, "/") ||
        al_equal(raw, "fx/") ||
        al_equal(raw, "f64/") ||
        al_equal(raw, "/=") ||
        (bytesFindByte(raw, 0n, 47n) < 0n))
        ? -1n
        : xarLastSlashLoop(raw, 0n, n, -1n)
    );
    if (((sl > 0n) &&
      (al_wrap((sl + 1n)) < n) &&
      al_truthy(xarQualPrefixOk(raw, al_sub(raw, 0n, sl), kw)))) {
      const pfx = al_sub(raw, 0n, sl);
      const mem = al_sub(raw, al_wrap((sl + 1n)), n);
      return (xarCppFmtModPath(pfx, kw) + "::" + xarCppSanitizeIdent(mem, kw));
    } else {
      return xarCppFixHead(xarSanLoop(raw, 0n, n, 0n, null, null, null), kw);
    }
  }
}

/** Look up the injective mangled C++ identifier via `scache` fast path, `mg:` override, or base sanitization. */
export function xarCppSanitizeIdent(raw: unknown, kw: unknown): unknown {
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
        return xarCppSanitizeIdentBase(raw, kw);
      }
    }
  }
}

/** Convert a raw Alien name to a keyword-safe PascalCase C++ identifier for structs, ADTs, and template parameters. */
export function xarCppPascalIdent(raw: unknown, kw: unknown): unknown {
  const base = xarPascalLoop(raw, 0n, al_len(raw), true, null);
  return xarCppFixHead(base, kw);
}

/** Look up the scanned original PascalCase declaration name for `raw` in `curmod` (preserving `IntList`, `GirKernel`, etc.). */
export function xarCppDeclPascal(raw: unknown, curmod: unknown, stbl: unknown, kw: unknown): unknown {
  const low = stringDowncase(raw);
  const qkey = ((curmod === null) ? low : (curmod + "/" + low));
  const hit = ((stbl === null) ? null : stbl.get(("__pascal_" + qkey)));
  const hit2 = (((hit === null) && (!(stbl === null))) ? stbl.get(("__pascal_" + low)) : hit);
  const base = (stringp(hit2) ? hit2 : xarPascalLoop(raw, 0n, al_len(raw), true, null));
  return xarCppFixHead(base, kw);
}

/** Collect user-defined function, macro, and `defvar` names across top-level and module forms to guard C++ prelude names. */
export function xarCppUserDefsLoop(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const f = head(stk);
    const rest = tail(stk);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarCppUserDefsLoop(rest, acc);
    } else if (((al_eq(head(f), sym("def")) ||
        al_eq(head(f), sym("defun")) ||
        al_eq(head(f), sym("def-")) ||
        al_eq(head(f), sym("defun-local"))) &&
      pairp(tail(f)) &&
      al_truthy(xarFnHdrP(head(tail(f)))))) {
      const [_fsym, fraw, _tps] = xarSplitFnHdr(head(tail(f)));
      return xarCppUserDefsLoop(rest, mapPut(acc, fraw, true));
    } else if (((al_eq(head(f), sym("defmacro")) || al_eq(head(f), sym("defvar"))) &&
      pairp(tail(f)) &&
      symbolp(head(tail(f))))) {
      return xarCppUserDefsLoop(rest, mapPut(acc, al_str(head(tail(f))), true));
    } else if ((al_eq(head(f), sym("module")) && pairp(tail(f)))) {
      return xarCppUserDefsLoop(xarAppendFast(tail(tail(f)), rest), acc);
    } else {
      return xarCppUserDefsLoop(rest, acc);
    }
  }
}

/** Mark slash-bearing top-level `def`/`defmacro`/`defvar` declarations with `tl:` so they never split as `mod::member`. */
export function xarCppTopSlashDefsLoop(forms: unknown, stbl: unknown, kw: unknown): unknown {
  if ((forms === null)) {
    return kw;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((!(pairp(f) && symbolp(head(f)) && pairp(tail(f))))) {
      return xarCppTopSlashDefsLoop(rem, stbl, kw);
    } else if (((al_eq(head(f), sym("def")) ||
        al_eq(head(f), sym("defun")) ||
        al_eq(head(f), sym("def-")) ||
        al_eq(head(f), sym("defun-local"))) &&
      al_truthy(xarFnHdrP(head(tail(f)))))) {
      const [_fsym, fraw, _tps] = xarSplitFnHdr(head(tail(f)));
      return xarCppTopSlashDefsLoop(rem, stbl, ((bytesFindByte(fraw, 0n, 47n) >= 0n) ? xarTopSlashMarkOne(fraw, stbl, kw) : kw));
    } else if (((al_eq(head(f), sym("defmacro")) || al_eq(head(f), sym("defvar"))) && symbolp(head(tail(f))))) {
      const raw = al_str(head(tail(f)));
      return xarCppTopSlashDefsLoop(rem, stbl, ((bytesFindByte(raw, 0n, 47n) >= 0n) ? xarTopSlashMarkOne(raw, stbl, kw) : kw));
    } else {
      return xarCppTopSlashDefsLoop(rem, stbl, kw);
    }
  }
}

/** Precompute base C++ identifiers and a raw-to-base map in one pass so collision checks avoid re-sanitizing symbols. */
export function xarCppMangleBasesAndMap(names: unknown, kw: unknown, bases: unknown, bmap: unknown): unknown {
  if ((names === null)) {
    return [bases, bmap];
  } else {
    const raw = head(names);
    const b = xarCppSanitizeIdentBase(raw, kw);
    return xarCppMangleBasesAndMap(tail(names), kw, mapPut(bases, b, true), mapPut(bmap, raw, b));
  }
}

/** Assign unique C++ identifiers across all symbols while populating the `scache` memo table for slash-free names. */
export function xarCppMangleAssign2(names: unknown, kw: unknown, bases: unknown, bmap: unknown, taken: unknown, ov: unknown, scache: unknown, udefs: unknown): unknown {
  if ((names === null)) {
    return [taken, ov, scache];
  } else {
    const raw = head(names);
    const b = bmap.get(raw);
    const ownerOk = (al_equal(taken.get(b), sym("internal")) && al_bool((udefs.get(raw) === null)));
    const cacheable = al_bool((bytesFindByte(raw, 0n, 47n) < 0n));
    if ((al_equal(raw, "_") || (!taken.has(b)) || al_truthy(ownerOk))) {
      return xarCppMangleAssign2(tail(names), kw, bases, bmap, mapPut(taken, b, raw), ov, (al_truthy(cacheable) ? mapPut(scache, raw, b) : scache), udefs);
    } else {
      const cand = xarMangleFresh(b, 2n, taken, bases);
      return xarCppMangleAssign2(tail(names), kw, bases, bmap, mapPut(taken, cand, raw), mapPut(ov, ("mg: " + raw), cand), (al_truthy(cacheable) ? mapPut(scache, raw, cand) : scache), udefs);
    }
  }
}

/** Build the per-program C++20 keyword, `tl:` slash-def, `scache`, and injective mangling table. */
export function xarCppBuildMangle(forms: unknown, stbl: unknown): unknown {
  const kw00 = mapPut(xarCppKwMap(), "qm-on", true);
  const kw01 = xarTopSlashMarks(stbl, xarMergeMap(kw00, xarQualModsLoop(forms, new Map())));
  const kw0 = xarCppTopSlashDefsLoop(forms, stbl, kw01);
  const names0 = xarCollectSyms(forms, null, new Map(), null);
  const names = xarAppendFast(names0, xarSynthCtorNames(forms, xarNameSet(names0, new Map()), null));
  const udefs = xarCppUserDefsLoop(forms, new Map());
  const inames = xarCppInternalNames();
  const res0 = mapPut(xarListToSet(xarCppHelperNames()), "_", true);
  const taken0 = xarMarkInternal(mapKeys(inames), res0);
  const kw1 = xarMangleMarksPfx(mapKeys(inames), "int: ", kw0);
  const [bases, bmap] = xarCppMangleBasesAndMap(names, kw0, new Map(), new Map());
  const [taken, ov, scache] = xarCppMangleAssign2(names, kw0, bases, bmap, taken0, new Map(), new Map(), udefs);
  return mapPut(xarMangleMarks(mapKeys(taken), xarMergeMap(kw1, ov)), sym("scache"), scache);
}

/** Fetch the prebuilt C++20 mangling/keyword table from the symbol table, falling back to the base keyword set. */
export function xarCppStblKw(stbl: unknown): unknown {
  const k = ((stbl === null) ? null : stbl.get("__kw_cpp"));
  if ((k === null)) {
    return xarCppKwMap();
  } else {
    return k;
  }
}

/** Format a top-level function name for C++20 (`main` is already reserved to `main_` via `xar-cpp-kw-map`). */
export function xarCppFnNameFor(raw: unknown, _curmod: unknown, kw: unknown): unknown {
  return xarCppSanitizeIdent(raw, kw);
}

/** Create a fresh C++20 lexical scope environment backed by the symbol table's mangling map. */
export function xarCppEnvEmpty(stbl: unknown): unknown {
  return [new Map(), new Map(), xarCppStblKw(stbl), null, new Map(), new Map()];
}

/** Allocate a collision-free C++20 local variable name, appending numeric suffixes when shadowing in-scope names. */
export function xarCppEnvAlloc(rawSym: unknown, env: unknown): unknown {
  const raw = (symbolp(rawSym) ? al_str(rawSym) : "v_");
  const kw = xarEnvKw(env);
  const base = xarCppSanitizeIdent(raw, kw);
  const rmap = xarEnvRmap(env);
  const used = xarEnvUsed(env);
  const needFresh = (al_bool(used.has(base)) || al_bool(kw.has(("int: " + base))));
  const chosen = (al_truthy(needFresh) ? xarEnvFreshLoop(base, 2n, used, kw) : base);
  const nrmap = mapPut(rmap, raw, chosen);
  const nused = mapPut(used, chosen, true);
  return [chosen, [nrmap, nused, kw, xarEnvCurmod(env), xarEnvAliases(env), xarEnvUnqual(env)]];
}

/** Allocate a fresh C++20 local variable name while keeping `_` intact as a discard marker. */
export function xarCppEnvAllocWild(rawSym: unknown, env: unknown): unknown {
  const raw = (symbolp(rawSym) ? al_str(rawSym) : "_");
  if (al_equal(raw, "_")) {
    return ["_", env];
  } else {
    return xarCppEnvAlloc(rawSym, env);
  }
}

/** Resolve a type or ADT variant name to its C++20 PascalCase identifier, qualifying cross-namespace inline modules with `::`. */
export function xarCppLookupPascal(raw: unknown, env: unknown, stbl: unknown, kw: unknown): unknown {
  const cm = xarEnvCurmod(env);
  const [tmod, mem] = xarResolveModSym(raw, true, env, stbl);
  if ((!(tmod === null))) {
    const qlow = (tmod + "/" + stringDowncase(mem));
    const hit = ((stbl === null) ? null : stbl.get(("__pascal_" + qlow)));
    const mbase = xarCppFixHead(((hit === null) ? xarPascalLoop(mem, 0n, al_len(mem), true, null) : hit), kw);
    if (((!(cm === null)) && al_equal(cm, tmod))) {
      return mbase;
    } else {
      return (xarCppFmtModPath(tmod, kw) + "::" + mbase);
    }
  } else {
    const n = al_len(raw);
    const sl = (
      (al_equal(raw, "/") ||
        al_equal(raw, "fx/") ||
        al_equal(raw, "f64/") ||
        al_equal(raw, "/=") ||
        (bytesFindByte(raw, 0n, 47n) < 0n))
        ? -1n
        : xarLastSlashLoop(raw, 0n, n, -1n)
    );
    if (((sl > 0n) &&
      (al_wrap((sl + 1n)) < n) &&
      al_truthy(xarQualPrefixOk(raw, al_sub(raw, 0n, sl), kw)))) {
      const pfx = al_sub(raw, 0n, sl);
      const mem_2 = al_sub(raw, al_wrap((sl + 1n)), n);
      const low = stringDowncase(raw);
      const hit = ((stbl === null) ? null : stbl.get(("__pascal_" + low)));
      const mbase = ((hit === null) ? xarPascalLoop(mem_2, 0n, al_len(mem_2), true, null) : hit);
      return (xarCppFmtModPath(pfx, kw) + "::" + xarCppFixHead(mbase, kw));
    } else {
      const low = stringDowncase(raw);
      const hit = ((stbl === null) ? null : stbl.get(("__pascal_" + low)));
      const base = ((hit === null) ? xarPascalLoop(raw, 0n, al_len(raw), true, null) : hit);
      return xarCppFixHead(base, kw);
    }
  }
}

/** Resolve a symbol reference in C++20 by checking local bindings, inline namespaces (`mod::fn`), and injective mangling. */
export function xarCppEnvLookup(raw: unknown, env: unknown, stbl: unknown): unknown {
  const hit = xarEnvRmap(env).get(raw);
  if (al_truthy(hit)) {
    return hit;
  } else {
    const kw = xarEnvKw(env);
    const cm = xarEnvCurmod(env);
    if (((bytesFindByte(raw, 0n, 47n) < 0n) &&
      al_truthy((() => {
        const uq = xarEnvUnqual(env);
        return (al_bool((uq === null)) || al_bool((!uq.has(stringDowncase(raw)))));
      })()))) {
      return xarCppSanitizeIdent(raw, kw);
    } else {
      const [tmod, mem] = xarResolveModSym(raw, null, env, stbl);
      if ((!(tmod === null))) {
        const mfn = xarCppSanitizeIdent(mem, kw);
        if (((!(cm === null)) && al_equal(cm, tmod))) {
          return mfn;
        } else {
          return (xarCppFmtModPath(tmod, kw) + "::" + mfn);
        }
      } else {
        return xarCppSanitizeIdent(raw, kw);
      }
    }
  }
}

/** Mark sanitized imported symbol names as used in the C++20 scope environment to prevent local shadowing collisions. */
export function xarCppAddUsedIdents(ks: unknown, kw: unknown, used: unknown): unknown {
  if ((ks === null)) {
    return used;
  } else {
    return xarCppAddUsedIdents(tail(ks), kw, mapPut(used, xarCppSanitizeIdent(head(ks), kw), true));
  }
}

/** Update C++20 scope aliases, unqualified imports, and reserved names from an `(import ...)` form. */
export function xarCppEnvApplyImport(env: unknown, f: unknown, stbl: unknown): unknown {
  if ((!(pairp(tail(f)) && symbolp(head(tail(f)))))) {
    return env;
  } else {
    const tm = stringDowncase(al_str(head(tail(f))));
    const [hasAl, alias, hasOn, onlys] = xarParseImportOpts(tail(tail(f)), null, null, null, null);
    const apfx = (al_truthy(hasAl) ? stringDowncase(al_str(alias)) : tm);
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
    const u1 = xarCppAddUsedIdents(mapKeys(uq1), kw, xarEnvUsed(env));
    const u2 = mapPut(u1, xarCppSanitizeIdent(apfx, kw), true);
    return xarEnvWithMod(xarEnvWithUsed(env, u2), xarEnvCurmod(env), al1, uq1);
  }
}

/** Pre-register top-level or module function names in the C++20 used-identifier set before rendering bodies. */
export function xarCppCollectTopDefs(forms: unknown, kw: unknown, curmod: unknown, used: unknown): unknown {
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
      return xarCppCollectTopDefs(rem, kw, curmod, mapPut(used, xarCppFnNameFor(fraw, curmod, kw), true));
    } else {
      return xarCppCollectTopDefs(rem, kw, curmod, used);
    }
  }
}

/** Populate the C++20 lexical rename map with top-level/module function and macro bindings. */
export function xarCppSeedDefNames(forms: unknown, rmap: unknown, kw: unknown, curmod: unknown): unknown {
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
      return xarCppSeedDefNames(tail(forms), mapPut(rmap, raw, xarCppFnNameFor(raw, curmod, kw)), kw, curmod);
    } else {
      return xarCppSeedDefNames(tail(forms), rmap, kw, curmod);
    }
  }
}

/** Seed a C++20 scope environment with top-level or namespace definition names and used-identifier reservations. */
export function xarCppEnvSeedTopDefs(forms: unknown, env: unknown): unknown {
  const kw = xarEnvKw(env);
  const cm = xarEnvCurmod(env);
  const u1 = xarCppCollectTopDefs(forms, kw, cm, xarEnvUsed(env));
  const rm = xarCppSeedDefNames(forms, xarEnvRmap(env), kw, cm);
  return [rm, u1, kw, cm, xarEnvAliases(env), xarEnvUnqual(env)];
}

/** Pick a collision-free C++20 template parameter name, preferring `<Base>T` (e.g. `OkT`, `ErrT`) before numeric suffixes. */
export function xarCppTparamFresh(base: unknown, taken: unknown): unknown {
  const candT = (base + "T");
  if ((!taken.has(candT))) {
    return candT;
  } else {
    return xarTparamFresh(base, 2n, taken);
  }
}

/** Insert a list of string names into a `taken` set map. */
export function xarCppAddStrSet(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else {
    return xarCppAddStrSet(tail(xs), mapPut(m, head(xs), true));
  }
}

/** Disambiguate C++20 template type parameters against prelude types, scope type declarations, and declaring struct/variant names. */
export function xarCppDisambigTparamsLoop(tps: unknown, kw: unknown, taken: unknown, accVs: unknown, tpmap: unknown): unknown {
  if ((tps === null)) {
    return [reverse(accVs), tpmap];
  } else {
    const tp = head(tps);
    const base = xarCppPascalIdent(tp, kw);
    const chosen = (taken.has(base) ? xarCppTparamFresh(base, taken) : base);
    const ntaken = mapPut(taken, chosen, true);
    const ntpmap = (tpmap.has(tp) ? tpmap : mapPut(tpmap, tp, chosen));
    return xarCppDisambigTparamsLoop(tail(tps), kw, ntaken, cons(chosen, accVs), ntpmap);
  }
}

/** Convert C++20 generic header parameters into distinct `typename` names that never shadow declared structs, ADTs, or variants. */
export function xarCppDisambigTparams(tps: unknown, kw: unknown, env: unknown, stbl: unknown, extraNames: unknown): unknown {
  const [vtps, _evs] = xarPartitionTparams(tps);
  if ((vtps === null)) {
    return [null, null];
  } else {
    const cm = ((env === null) ? null : xarEnvCurmod(env));
    const topTs = ((stbl === null) ? null : stbl.get("__cpp_decl_types_top"));
    const modTs = (((stbl === null) || (cm === null)) ? null : stbl.get(("__cpp_decl_types_" + cm)));
    const t0 = ((topTs === null) ? new Map() : topTs);
    const t1 = ((modTs === null) ? t0 : xarMergeMap(t0, modTs));
    const t2 = xarCppAddStrSet(["AlVal", "AlSym", "AlPid", "AlPair", "AlMap", "AlBox", "Std"], t1);
    const taken = xarCppAddStrSet(extraNames, t2);
    return xarCppDisambigTparamsLoop(vtps, kw, taken, null, new Map());
  }
}

/** Translate a list of Alien type expressions into C++20 type strings while respecting template type parameters in scope. */
export function xarCppRenderTypeList(tys: unknown, kw: unknown, env: unknown, stbl: unknown, tpset: unknown, acc: unknown): unknown {
  if ((tys === null)) {
    return reverse(acc);
  } else {
    return xarCppRenderTypeList(tail(tys), kw, env, stbl, tpset, cons(xarCppRenderTypeTp(head(tys), kw, env, stbl, tpset), acc));
  }
}

/** Translate an Alien gradual type into idiomatic C++20 type syntax (`int64_t`, `double`, `std::vector`, `std::optional`, `AlBox`, etc.). */
export function xarCppRenderTypeTp(ty0: unknown, kw: unknown, env: unknown, stbl: unknown, tpset: unknown): unknown {
  const ty = xarCanonOrNilTy(ty0);
  const effTp = xarEffTpset(tpset, stbl);
  const boxSet = ((stbl === null) ? null : stbl.get("__cpp_box_types"));
  if (symbolp(ty)) {
    const [isb, nm] = xarStripBang(stringDowncase(al_str(ty)));
    const rawSym = (al_truthy(isb) ? al_sub(al_str(ty), 1n, al_len(al_str(ty))) : al_str(ty));
    if (((!(effTp === null)) && effTp.has(nm))) {
      const hit = effTp.get(nm);
      if (stringp(hit)) {
        return hit;
      } else {
        return xarCppPascalIdent(nm, kw);
      }
    } else if ((al_equal(nm, "i64") || al_equal(nm, "int") || al_equal(nm, "fixnum"))) {
      return "int64_t";
    } else if (al_equal(nm, "i32")) {
      return "int32_t";
    } else if (al_equal(nm, "u32")) {
      return "uint32_t";
    } else if (al_equal(nm, "u64")) {
      return "uint64_t";
    } else if (al_equal(nm, "u8")) {
      return "uint8_t";
    } else if (al_truthy(xarStrEq2(nm, "f64", "float"))) {
      return "double";
    } else if (al_equal(nm, "f32")) {
      return "float";
    } else if (al_truthy(xarStrEq2(nm, "bool", "boolean"))) {
      return "bool";
    } else if ((al_equal(nm, "str") || al_equal(nm, "string") || al_equal(nm, "slice"))) {
      return "std::string";
    } else if (al_truthy(xarStrEq2(nm, "sym", "symbol"))) {
      return "AlSym";
    } else if (al_equal(nm, "f64-vec")) {
      return "std::vector<double>";
    } else if (al_equal(nm, "i64-vec")) {
      return "std::vector<int64_t>";
    } else if (al_equal(nm, "f32-vec")) {
      return "std::vector<float>";
    } else if (al_equal(nm, "i32-vec")) {
      return "std::vector<int32_t>";
    } else if (al_equal(nm, "u8-vec")) {
      return "std::vector<uint8_t>";
    } else if (al_equal(nm, "pid")) {
      return "AlPid<>";
    } else if ((al_equal(nm, "any") || al_equal(nm, "val") || al_equal(nm, "t"))) {
      return "AlVal";
    } else if ((al_equal(nm, "list") || al_equal(nm, "vec") || al_equal(nm, "vector") || al_equal(nm, "pvec"))) {
      return "std::vector<AlVal>";
    } else if (al_equal(nm, "map")) {
      return "AlMap";
    } else if (al_equal(nm, "pair")) {
      return "AlPair";
    } else if (al_equal(nm, "tuple")) {
      return "std::vector<AlVal>";
    } else if (al_equal(nm, "future")) {
      return "AlVal";
    } else {
      const res = xarCppLookupPascal(rawSym, env, stbl, kw);
      if (((!(boxSet === null)) && boxSet.has(nm))) {
        return ("AlBox<" + res + ">");
      } else {
        return res;
      }
    }
  } else if ((pairp(ty) && symbolp(head(ty)))) {
    const [_isb, hn] = xarStripBang(stringDowncase(al_str(head(ty))));
    const args = xarStripEffTypeArgs(tail(ty), hn, stbl, xarEnvToModCtx(env));
    const stblNobox = ((boxSet === null) ? stbl : mapPut(stbl, "__cpp_box_types", null));
    if (al_equal(hn, "?")) {
      const inner = (pairp(args) ? xarCppRenderTypeTp(head(args), kw, env, stbl, tpset) : "AlVal");
      return ("std::optional<" + inner + ">");
    } else if (al_equal(hn, "tuple")) {
      const ts = xarCppRenderTypeList(args, kw, env, stbl, tpset, null);
      if ((ts === null)) {
        return "std::vector<AlVal>";
      } else {
        return ("std::tuple<" + stringJoin(ts, ", ") + ">");
      }
    } else if (al_equal(hn, "future")) {
      return "AlVal";
    } else if ((al_equal(hn, "list") || al_equal(hn, "vec") || al_equal(hn, "pvec"))) {
      const elem = (pairp(args) ? xarCppRenderTypeTp(head(args), kw, env, stblNobox, tpset) : "AlVal");
      const vlen = (al_equal(hn, "list") ? -1n : xarVecTailLen(args));
      if ((vlen < 0n)) {
        return ("std::vector<" + elem + ">");
      } else {
        return ("std::vector<" + elem + ">" + xarLenCmt(vlen));
      }
    } else if (al_truthy(xarPrimVecHeadP(hn))) {
      const vlen = xarPrimVecLen(args);
      if ((vlen < 0n)) {
        return xarCppRenderTypeTp(head(ty), kw, env, stbl, tpset);
      } else {
        return ("std::vector<" + xarCppPrimVecElem(hn) + ">" + xarLenCmt(vlen));
      }
    } else if (al_equal(hn, "map")) {
      const kt = (pairp(args) ? xarCppRenderTypeTp(head(args), kw, env, stblNobox, tpset) : "AlVal");
      const vt = (
        (pairp(args) && pairp(tail(args)))
          ? xarCppRenderTypeTp(head(tail(args)), kw, env, stblNobox, tpset)
          : "AlVal"
      );
      return ("std::unordered_map<" + kt + ", " + vt + ">");
    } else if (al_equal(hn, "pair")) {
      const at = (pairp(args) ? xarCppRenderTypeTp(head(args), kw, env, stbl, tpset) : "AlVal");
      const bt = (
        (pairp(args) && pairp(tail(args)))
          ? xarCppRenderTypeTp(head(tail(args)), kw, env, stbl, tpset)
          : "AlVal"
      );
      return ("std::pair<" + at + ", " + bt + ">");
    } else if (al_equal(hn, "values")) {
      const ts = xarCppRenderTypeList(args, kw, env, stbl, tpset, null);
      if ((ts === null)) {
        return "AlVal";
      } else if ((tail(ts) === null)) {
        return head(ts);
      } else {
        return ("std::tuple<" + stringJoin(ts, ", ") + ">");
      }
    } else if (al_truthy(xarStrEq2(hn, "fn", "function"))) {
      const ps = (
        (pairp(args) && al_truthy(xarProperListP(head(args))))
          ? xarCppRenderTypeList(head(args), kw, env, stblNobox, tpset, null)
          : null
      );
      const rt = (
        (pairp(args) && pairp(tail(args)))
          ? xarCppRenderRetTypeTp(head(tail(args)), kw, env, stblNobox, tpset)
          : "AlVal"
      );
      return ("std::function<" + rt + "(" + stringJoin(ps, ", ") + ")>");
    } else if (al_equal(hn, "struct")) {
      if ((pairp(args) && (tail(args) === null))) {
        return xarCppRenderTypeTp(head(args), kw, env, stbl, tpset);
      } else {
        return "AlVal";
      }
    } else if (al_equal(hn, "or")) {
      const ts = xarDedupStrs(xarStripBlkCmtsList(xarCppRenderTypeList(xarFlattenOrArgs(args), kw, env, stbl, tpset, null), null));
      if ((ts === null)) {
        return "AlVal";
      } else if ((tail(ts) === null)) {
        return head(ts);
      } else {
        return ("AlVal /* " + stringJoin(ts, " | ") + " */");
      }
    } else if (al_equal(hn, "pid")) {
      if (pairp(args)) {
        return ("AlPid<" + xarCppRenderTypeTp(head(args), kw, env, stbl, tpset) + ">");
      } else {
        return "AlPid<>";
      }
    } else {
      const cname = xarCppLookupPascal(al_str(head(ty)), env, stbl, kw);
      const ts = xarCppRenderTypeList(args, kw, env, stblNobox, effTp, null);
      const res = ((ts === null) ? cname : (cname + "<" + stringJoin(ts, ", ") + ">"));
      if (((!(boxSet === null)) && boxSet.has(hn))) {
        return ("AlBox<" + res + ">");
      } else {
        return res;
      }
    }
  } else {
    return "AlVal";
  }
}

/** Translate an Alien type expression into C++20 syntax without active generic type parameters. */
export function xarCppRenderType(ty: unknown, kw: unknown, env: unknown, stbl: unknown): unknown {
  return xarCppRenderTypeTp(ty, kw, env, stbl, null);
}

/** Format a C++20 function return type, mapping `(values ...)` annotations to `std::tuple<...>`. */
export function xarCppRenderRetTypeTp(ty: unknown, kw: unknown, env: unknown, stbl: unknown, tpset: unknown): unknown {
  return xarCppRenderTypeTp(ty, kw, env, stbl, tpset);
}

/** Format a C++20 function return type without active generic type parameters. */
export function xarCppRenderRetType(ty: unknown, kw: unknown, env: unknown, stbl: unknown): unknown {
  return xarCppRenderRetTypeTp(ty, kw, env, stbl, null);
}

/** Check whether a return type annotation is a multi-value `(values ...)` of arity >= 2. */
export function xarCppMultiRetTyP(ty: unknown): unknown {
  return (
    pairp(ty) &&
    (
      symbolp(head(ty)) &&
      (
        al_equal(stringDowncase(al_str(head(ty))), "values") &&
        al_bool((xarProperListLen(tail(ty)) >= 2n))
      )
    )
  );
}

/** Build a concrete `std::tuple<AlVal, ...>` return type of arity `n` so inferred multi-return functions never emit deduced `auto` prototypes. */
export function xarCppTupleAlvalLoop(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return ("std::tuple<" + stringJoin(acc, ", ") + ">");
  } else {
    return xarCppTupleAlvalLoop(al_wrap((n - 1n)), cons("AlVal", acc));
  }
}

/** C++ name of a trait concept, honoring the declaration's own casing. */
export function xarCppTraitName(traw: string, stbl: unknown, kw: unknown): string {
  return xarPascalIdent(al_map_get_or(stbl, ("__trait_pascal_" + stringDowncase(traw)), traw), kw);
}

/**
 * Per-method parameter name of a concept requirement (`m2_y`), so two methods declaring the same
 * parameter name with different types never collapse into one unsatisfiable requirement.
 */
export function xarCppConceptPname(mraw: string, pname: string, kw: unknown): string {
  return xarCppSanitizeIdent((stringDowncase(mraw) + "-" + pname), kw);
}

/** Collect the `Type name` parameters one trait method contributes to a concept's `requires` clause. */
export function xarCppConceptParamsOne(params: unknown, mraw: string, env: unknown, stbl: unknown, kw: unknown, tpset: unknown, acc: unknown): unknown {
  if ((!pairp(params))) {
    return acc;
  } else {
    const [psym, hasTy, ty] = xarSplitTypedItem(head(params));
    return xarCppConceptParamsOne(tail(params), mraw, env, stbl, kw, tpset, cons(
      ((al_truthy(hasTy) ? xarCppRenderTypeTp(ty, kw, env, stbl, tpset) : "AlVal") + " " + xarCppConceptPname(mraw, al_str(psym), kw)),
      acc
    ));
  }
}

/** Walk every trait method, gathering the `requires` parameter list of the generated concept. */
export function xarCppConceptParams(ms: unknown, env: unknown, stbl: unknown, kw: unknown, tpset: unknown, seen: unknown, acc: unknown): unknown {
  if ((ms === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const [mraw, params, _hr, _rt] = xarTraitMethodParts(head(ms));
    return xarCppConceptParams(tail(ms), env, stbl, kw, tpset, seen, xarCppConceptParamsOne(params, mraw, env, stbl, kw, tpset, acc));
  }
}

/**
 * Alien name a C++ impl method is rendered under: its own name, which the overload set keys on, or
 * a trait-qualified name when an ordinary top-level function already owns that name.
 */
export function xarCppMethodRaw(tlow: string, mraw: string, stbl: unknown): string {
  const mlow = stringDowncase(mraw);
  if (al_truthy(xarTraitOwnsMethodP(tlow, mlow, stbl))) {
    return mraw;
  } else {
    return (tlow + "-" + mlow);
  }
}

/**
 * Render one C++20 impl member's comment-stripped parameter-type list so overloads whose C++ types
 * collapse (zero-arg methods or different-length `std::vector<T>` impls) can be detected.
 */
export function xarCppMemberPtysLoop(params: unknown, kw: unknown, env: unknown, stbl: unknown, acc: XarStrlist): string {
  if ((!pairp(params))) {
    return stringJoin(reverse(acc), ",");
  } else {
    const [_ps, hasTy, ty] = xarSplitTypedItem(head(params));
    const ts = (al_truthy(hasTy) ? xarStripBlkCmts(xarCppRenderType(ty, kw, env, stbl)) : "auto");
    return xarCppMemberPtysLoop(tail(params), kw, env, stbl, cons(ts, acc));
  }
}

/** Canonical C++ overload signature key of an impl member (`name(T1,T2)` with `/* len=N * /` stripped). */
export function xarCppMemberSigKey(d: unknown, tlow: string, env: unknown, stbl: unknown): string {
  const base = xarCppMethodRaw(tlow, xarImplMemberName(d), stbl);
  const kw = xarEnvKw(env);
  const [params, _hr, _rt] = xarDefSigParts(d);
  return (stringDowncase(base) + "(" + xarCppMemberPtysLoop(params, kw, env, stbl, null) + ")");
}

/** Check whether any member of one impl shares the given C++ overload signature key. */
export function xarCppImplHasSigP(ds: unknown, sig: string, tlow: string, env: unknown, stbl: unknown): boolean {
  if ((ds === null)) {
    return null;
  } else if (al_equal(xarCppMemberSigKey(head(ds), tlow, env, stbl), sig)) {
    return true;
  } else {
    return xarCppImplHasSigP(tail(ds), sig, tlow, env, stbl);
  }
}

/**
 * True when an earlier impl of trait `tlow` (before `target`) already defines an overload with the
 * same C++ parameter signature `sig`.
 */
export function xarCppEarlierHasSigP(impls: unknown, target: unknown, sig: string, tlow: string, env: unknown, stbl: unknown): boolean {
  if ((impls === null)) {
    return null;
  } else if (al_equal(head(impls), target)) {
    return null;
  } else if (al_truthy(xarCppImplHasSigP(xarImplMembers(head(impls)), sig, tlow, env, stbl))) {
    return true;
  } else {
    return xarCppEarlierHasSigP(tail(impls), target, sig, tlow, env, stbl);
  }
}

/** Test whether a C++20 parameter-type list contains at least one plain `bool` parameter. */
export function xarCppHasBoolPtyP(ptypes: unknown): boolean {
  if ((!pairp(ptypes))) {
    return null;
  } else if (al_equal(xarStripBlkCmts(head(ptypes)), "bool")) {
    return true;
  } else {
    return xarCppHasBoolPtyP(tail(ptypes));
  }
}

/**
 * True when a `bool` impl member should render its body under a per-impl helper and expose a
 * C++20 `std::same_as<bool> || std::same_as<std::nullptr_t>` forwarding template on the trait
 * method name, so string literals (`const char*`) bind to `std::string` instead of `bool` and
 * `nullptr` (`nil`) binds to `bool` instead of `std::string(nullptr)`.
 */
export function xarCppBoolWrapP(f: unknown, d: unknown, tlow: string, env: unknown, stbl: unknown): boolean {
  const [_traw, ty] = xarImplHdr(f);
  if ((!(al_equal(xarTyHeadLabel(ty), "bool")))) {
    return null;
  } else {
    const sig = xarCppMemberSigKey(d, tlow, env, stbl);
    const collides = xarCppEarlierHasSigP(xarTraitImpls(tlow, stbl), f, sig, tlow, env, stbl);
    if (al_truthy(collides)) {
      return null;
    } else {
      const params = head(tail(tail(d)));
      if ((!((params === null) || pairp(params)))) {
        return null;
      } else {
        const [_pns, ptypes, hasRest, _pr, _up, _e1] = xarCppBindParams(params, null, env, stbl);
        return ((!al_truthy(hasRest)) ? xarCppHasBoolPtyP(ptypes) : null);
      }
    }
  }
}

/**
 * Assemble template parameters, `requires` clauses, wrapper parameters, and forwarding arguments
 * for a C++20 constrained `bool` trait overload.
 */
export function xarCppBoolWrapParts(pnames: unknown, ptypes: unknown, idx: bigint, accTp: unknown, accReq: unknown, accP: unknown, accArg: unknown): unknown {
  if (((!pairp(pnames)) || (!pairp(ptypes)))) {
    return [reverse(accTp), reverse(accReq), reverse(accP), reverse(accArg)];
  } else {
    const pn = head(pnames);
    const pt = head(ptypes);
    const isBool = al_equal(xarStripBlkCmts(pt), "bool");
    if (al_truthy(isBool)) {
      const tv = ("XarB" + al_str(idx));
      return xarCppBoolWrapParts(tail(pnames), tail(ptypes), al_wrap((idx + 1n)), cons(("typename " + tv), accTp), cons(
        ("(std::same_as<std::decay_t<" + tv + ">, bool> || std::same_as<std::decay_t<" + tv + ">, std::nullptr_t>)"),
        accReq
      ), cons((tv + " " + pn), accP), cons(("static_cast<bool>(" + pn + ")"), accArg));
    } else {
      return xarCppBoolWrapParts(tail(pnames), tail(ptypes), al_wrap((idx + 1n)), accTp, accReq, cons((pt + " " + pn), accP), cons(("std::move(" + pn + ")"), accArg));
    }
  }
}

/**
 * Emit the constrained inline forwarding template overload of one `bool` impl member so `const char*`
 * never beats `std::string` via pointer-to-bool conversion and `nullptr` dispatches to `bool`.
 */
export function xarCppBoolWrapDecl(f: unknown, d: unknown, tlow: string, env: unknown, stbl: unknown): string {
  const [traw, ty] = xarImplHdr(f);
  const kw = xarEnvKw(env);
  const cm = xarEnvCurmod(env);
  const mraw = xarImplMemberName(d);
  const ovName = xarCppFnNameFor(xarCppMethodRaw(tlow, mraw, stbl), cm, kw);
  const helperName = xarCppFnNameFor((xarImplBaseRaw(traw, ty) + "-" + stringDowncase(mraw)), cm, kw);
  const params = head(tail(tail(d)));
  const rest = tail(tail(tail(d)));
  const modCtx = xarEnvToModCtx(env);
  const [hasRet, rawRet, _hc, _cs, _rq, _en, _dc, body] = xarSplitDefunPartsEv(rest, null);
  const [retTyExpr, _hrp, _rpred] = (al_truthy(hasRet) ? xarSplitRetRefinementTp(rawRet, stbl, null, modCtx) : [null, null, null]);
  const [pnames, ptypes, _hasRest, _pr, _up, env1] = xarCppBindParams(params, null, env, stbl);
  const inferredMv = (al_truthy(hasRet) ? 0n : xarCppBodyValuesArity(body));
  const retAnn = (al_truthy(hasRet) ? xarCppRenderRetTypeTp(retTyExpr, kw, env1, stbl, null) : ((inferredMv >= 2n) ? xarCppTupleAlvalLoop(inferredMv, null) : "AlVal"));
  const [tps, reqs, wps, wargs] = xarCppBoolWrapParts(pnames, ptypes, 0n, null, null, null, null);
  return ("template <" + stringJoin(tps, ", ") + ">\n" + "requires (" + stringJoin(reqs, " && ") + ")\n" + "[[nodiscard]] inline " + retAnn + " " + ovName + "(" + stringJoin(wps, ", ") + ") {\n" + "  return " + helperName + "(" + stringJoin(wargs, ", ") + ");\n" + "}\n");
}

/**
 * Rename one C++20 impl member when its trait does not own the bare method name, when an earlier
 * impl already claims the exact same C++ overload signature, or when a `bool` impl member is
 * fronted by a constrained forwarding template.
 */
export function xarCppImplMemberFor(f: unknown, d: unknown, tlow: string, env: unknown, stbl: unknown): unknown {
  const mraw = xarImplMemberName(d);
  const sig = xarCppMemberSigKey(d, tlow, env, stbl);
  const collides = xarCppEarlierHasSigP(xarTraitImpls(tlow, stbl), f, sig, tlow, env, stbl);
  if ((al_truthy(collides) || al_truthy(xarCppBoolWrapP(f, d, tlow, env, stbl)))) {
    const [traw, ty] = xarImplHdr(f);
    return xarImplMemberRename(xarImplBaseRaw(traw, ty), d);
  } else if (al_truthy(xarTraitOwnsMethodP(tlow, stringDowncase(mraw), stbl))) {
    return d;
  } else {
    return cons(head(d), cons(stringToSymbol(xarCppMethodRaw(tlow, mraw, stbl)), tail(tail(d))));
  }
}

/** Rename every member of an impl that needs a trait-qualified or collision-disambiguated C++ name. */
export function xarCppImplMembersNamed(f: unknown, tlow: string, env: unknown, stbl: unknown): unknown {
  return xarMapList(
    xarImplMembers(f),
    ((d) => {
      return xarCppImplMemberFor(f, d, tlow, env, stbl);
    })
  );
}

/** Emit one `{ m(x, y) } -> std::convertible_to<R>;` requirement per trait method. */
export function xarCppConceptReqs(ms: unknown, tlow: string, env: unknown, stbl: unknown, kw: unknown, tpset: unknown, acc: XarStrlist): string {
  if ((ms === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const [mraw, params, hasRet, ret] = xarTraitMethodParts(head(ms));
    const call = (xarCppFnNameFor(xarCppMethodRaw(tlow, mraw, stbl), xarEnvCurmod(env), kw) + "(" + xarCppConceptArgs(params, mraw, kw, null) + ")");
    return xarCppConceptReqs(tail(ms), tlow, env, stbl, kw, tpset, cons(
      (
        al_truthy(hasRet)
          ? ("  { " + call + " } -> std::convertible_to<" + xarCppRenderRetTypeTp(ret, kw, env, stbl, tpset) + ">;\n")
          : ("  { " + call + " };\n")
      ),
      acc
    ));
  }
}

/** Argument names of one trait method, as the concept's requirement spells them. */
export function xarCppConceptArgs(params: unknown, mraw: string, kw: unknown, acc: XarStrlist): string {
  if ((!pairp(params))) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const [psym, _ht, _ty] = xarSplitTypedItem(head(params));
    return xarCppConceptArgs(tail(params), mraw, kw, cons(xarCppConceptPname(mraw, al_str(psym), kw), acc));
  }
}

/** Emit prototypes (and constrained `bool` forwarding templates) for every member of one impl. */
export function xarCppImplProtosFor(f: unknown, ds: unknown, tlow: string, env: unknown, stbl: unknown, acc: XarStrlist): string {
  if ((ds === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const d = head(ds);
    const named = xarCppImplMemberFor(f, d, tlow, env, stbl);
    const proto = xarCppRenderDefunProto(named, "pub", env, stbl);
    const wrap = (
      al_truthy(xarCppBoolWrapP(f, d, tlow, env, stbl))
        ? xarCppBoolWrapDecl(f, d, tlow, env, stbl)
        : ""
    );
    return xarCppImplProtosFor(f, tail(ds), tlow, env, stbl, cons((proto + wrap), acc));
  }
}

/** Emit constrained `bool` forwarding templates for an orphan impl whose trait was not declared here. */
export function xarCppImplBoolWraps(f: unknown, ds: unknown, tlow: string, env: unknown, stbl: unknown, acc: XarStrlist): string {
  if ((ds === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const d = head(ds);
    const wrap = (
      al_truthy(xarCppBoolWrapP(f, d, tlow, env, stbl))
        ? (xarCppBoolWrapDecl(f, d, tlow, env, stbl) + "\n")
        : ""
    );
    return xarCppImplBoolWraps(f, tail(ds), tlow, env, stbl, ((al_len(wrap) === 0n) ? acc : cons(wrap, acc)));
  }
}

/**
 * Hoist the prototypes of every impl method of a trait above its concept, so unqualified lookup in
 * the concept and in later constrained templates finds the whole overload set.
 */
export function xarCppTraitImplProtos(impls: unknown, tlow: string, env: unknown, stbl: unknown, acc: XarStrlist): string {
  if ((impls === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xarCppTraitImplProtos(tail(impls), tlow, env, stbl, cons(xarCppImplProtosFor(head(impls), xarImplMembers(head(impls)), tlow, env, stbl, null), acc));
  }
}

/** Prototypes of one impl's members. */
export function xarCppImplProtos(ds: unknown, env: unknown, stbl: unknown, acc: XarStrlist): string {
  if ((ds === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xarCppImplProtos(tail(ds), env, stbl, cons(xarCppRenderDefunProto(head(ds), "pub", env, stbl), acc));
  }
}

/**
 * Render a Wave-T9C trait as a C++20 concept: the impls provide plain overloads, so the concept
 * states exactly the call expressions a conforming type must support.
 */
export function xarCppRenderTraitEnv(f: unknown, env: unknown, stbl: unknown): unknown {
  const [traw, tyvar] = xarTraitHdr(f);
  const kw = xarEnvKw(env);
  const tlow = stringDowncase(traw);
  const cname = xarCppTraitName(traw, stbl, kw);
  const tvlow = (al_equal(tyvar, "") ? "a" : tyvar);
  const tv = xarPascalIdent(tvlow, kw);
  const tpset = mapPut(new Map(), tvlow, tv);
  const stblTp = xarStblWithTpset(stbl, tpset);
  const ms = xarTraitMethods(f);
  const protos = xarCppTraitImplProtos(xarTraitImpls(tlow, stbl), tlow, env, stbl, null);
  const ps = xarCppConceptParams(ms, env, stblTp, kw, tpset, new Map(), null);
  const reqs = xarCppConceptReqs(ms, tlow, env, stblTp, kw, tpset, null);
  return (((al_len(protos) === 0n) ? "" : (protos + "\n")) + "// " + xarCppSanitizeComment(xarTraitNote(cname), null) + "\n" + "template <typename " + tv + ">\n" + (
    (al_len(reqs) === 0n)
      ? ("concept " + cname + " = true;\n\n")
      : ("concept " + cname + " = requires" + ((al_len(ps) === 0n) ? "" : ("(" + ps + ")")) + " {\n" + reqs + "};\n\n")
  ));
}

/**
 * Render a Wave-T9C impl in C++20: each member becomes a plain overload of the trait method, which
 * is exactly the zero-overhead static dispatch the concept checks for.
 */
export function xarCppRenderImplEnv(f: unknown, env: unknown, stbl: unknown): unknown {
  const [traw, ty] = xarImplHdr(f);
  const kw = xarEnvKw(env);
  const tlow = stringDowncase(traw);
  const cname = xarCppTraitName(traw, stbl, kw);
  const wraps = (
    (xarTraitFormOf(tlow, stbl) === null)
      ? xarCppImplBoolWraps(f, xarImplMembers(f), tlow, env, stbl, null)
      : ""
  );
  return ("// " + xarCppSanitizeComment(("Alien impl (" + cname + " " + xarTyExprLabel(ty) + ")"), null) + "\n" + xarCppRenderImplDefs(xarCppImplMembersNamed(f, tlow, env, stbl), env, stbl, null) + wraps);
}

/** Render the member definitions of a C++20 impl as overloads of the trait method name. */
export function xarCppRenderImplDefs(ds: unknown, env: unknown, stbl: unknown, acc: XarStrlist): string {
  if ((ds === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xarCppRenderImplDefs(tail(ds), env, stbl, cons(xarCppRenderDefunEnv(head(ds), "pub", env, stbl), acc));
  }
}

/** Format C++20 template header `template <typename A, typename B>\n` (or with `= AlVal` defaults on class/alias templates). */
export function xarCppFmtTparamsDeclOpts(tvars: unknown, withDefaults: unknown, acc: unknown): unknown {
  if ((tvars === null)) {
    if ((acc === null)) {
      return "";
    } else {
      return ("template <" + stringJoin(reverse(acc), ", ") + ">\n");
    }
  } else {
    const entry = (
      al_truthy(withDefaults)
        ? ("typename " + head(tvars) + " = AlVal")
        : ("typename " + head(tvars))
    );
    return xarCppFmtTparamsDeclOpts(tail(tvars), withDefaults, cons(entry, acc));
  }
}

/** Format C++20 template header `template <typename A, typename B>\n` without default template arguments. */
export function xarCppFmtTparamsDecl(tvars: unknown, acc: unknown): unknown {
  return xarCppFmtTparamsDeclOpts(tvars, null, acc);
}

/**
 * Format one constrained C++20 template parameter: the terse `Ord A` form for a single constraint,
 * plain `typename A` when several constraints move to the trailing `requires` clause.
 */
export function xarCppTparamEntry(tv: unknown, cs: unknown, stbl: unknown, kw: unknown, withDefaults: unknown, multi: unknown): string {
  const head_2 = (
    (al_truthy(multi) || (cs === null))
      ? ("typename " + tv)
      : (xarCppTraitName(head(cs), stbl, kw) + " " + tv)
  );
  if (al_truthy(withDefaults)) {
    return (head_2 + " = AlVal");
  } else {
    return head_2;
  }
}

/** Build the trailing `requires (Ord<A> && Eq<A>)` clause for parameters carrying several constraints. */
export function xarCppRequiresTerms(tvars: unknown, bounds: unknown, stbl: unknown, kw: unknown, acc: XarStrlist): XarStrlist {
  if ((tvars === null)) {
    return reverse(acc);
  } else {
    const cs = ((bounds === null) ? null : head(bounds));
    return xarCppRequiresTerms(tail(tvars), ((bounds === null) ? null : tail(bounds)), stbl, kw, xarRevAppend(
      xarMapList(
        cs,
        ((c) => {
          return (xarCppTraitName(c, stbl, kw) + "<" + head(tvars) + ">");
        })
      ),
      acc
    ));
  }
}

/**
 * Format the C++20 template header of a Wave-T9C constrained declaration, keeping declaration and
 * definition textually identical so the two agree on their constraints.
 */
export function xarCppTparamsDeclB(tvars: unknown, bounds: unknown, stbl: unknown, kw: unknown, withDefaults: unknown, acc: XarStrlist): string {
  const multi = xarMultiBoundP(bounds);
  if ((tvars === null)) {
    return "";
  } else {
    return ("template <" + stringJoin(xarCppTparamEntries(tvars, bounds, stbl, kw, withDefaults, multi, null), ", ") + ">\n" + (
      al_truthy(multi)
        ? ("requires (" + stringJoin(xarCppRequiresTerms(tvars, bounds, stbl, kw, null), " && ") + ")\n")
        : ""
    ));
  }
}

/** Format every constrained template parameter of a declaration in order. */
export function xarCppTparamEntries(tvars: unknown, bounds: unknown, stbl: unknown, kw: unknown, withDefaults: unknown, multi: unknown, acc: XarStrlist): XarStrlist {
  if ((tvars === null)) {
    return reverse(acc);
  } else {
    return xarCppTparamEntries(tail(tvars), ((bounds === null) ? null : tail(bounds)), stbl, kw, withDefaults, multi, cons(
      xarCppTparamEntry(head(tvars), ((bounds === null) ? null : head(bounds)), stbl, kw, withDefaults, multi),
      acc
    ));
  }
}

/** Format C++20 template argument list `<A, B>` when type params are non-empty. */
export function xarCppFmtTparamsUse(tvars: unknown): unknown {
  if ((tvars === null)) {
    return "";
  } else {
    return ("<" + stringJoin(tvars, ", ") + ">");
  }
}

/** Follow prescanned C++20 `type` alias expansions up to 8 hops so `OptScore`/`StrList`/`ScoreCard` resolve to `std::optional`/`std::vector`/`std::tuple`. */
export function xarCppResolveAliasLoop(ty: unknown, cm: unknown, aliases: unknown, depth: unknown): unknown {
  if (((!stringp(ty)) || (aliases === null) || (depth <= 0n))) {
    return ty;
  } else {
    const q = ((cm === null) ? null : aliases.get((cm + "::" + ty)));
    const hit = (stringp(q) ? q : aliases.get(ty));
    if ((stringp(hit) && (!(al_equal(hit, ty))))) {
      return xarCppResolveAliasLoop(hit, cm, aliases, al_wrap((depth - 1n)));
    } else {
      return ty;
    }
  }
}

/** Resolve a rendered C++20 type string through any prescanned `type` aliases in scope. */
export function xarCppResolveAlias(ty: unknown, env: unknown, stbl: unknown): unknown {
  if (((!stringp(ty)) || (stbl === null))) {
    return ty;
  } else {
    const aliases = stbl.get("__cpp_aliases");
    const cm = ((env === null) ? null : xarEnvCurmod(env));
    if ((aliases === null)) {
      return ty;
    } else {
      return xarCppResolveAliasLoop(ty, cm, aliases, 8n);
    }
  }
}

/** Split top-level comma-separated template arguments inside `<...>` respecting nested angle brackets. */
export function xarCppSplitTargsLoop(s: unknown, i: unknown, n: unknown, start: unknown, depth: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    const part = xarCppTrimSpaces(al_sub(s, start, n));
    return reverse(((al_len(part) > 0n) ? cons(part, acc) : acc));
  } else {
    const c = al_at(s, i);
    if ((c === 60n)) {
      return xarCppSplitTargsLoop(s, al_wrap((i + 1n)), n, start, al_wrap((depth + 1n)), acc);
    } else if ((c === 62n)) {
      return xarCppSplitTargsLoop(s, al_wrap((i + 1n)), n, start, ((depth > 0n) ? al_wrap((depth - 1n)) : 0n), acc);
    } else if (((c === 44n) && (depth === 0n))) {
      const part = xarCppTrimSpaces(al_sub(s, start, i));
      return xarCppSplitTargsLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), 0n, cons(part, acc));
    } else {
      return xarCppSplitTargsLoop(s, al_wrap((i + 1n)), n, start, depth, acc);
    }
  }
}

/** Strip leading and trailing ASCII spaces from a template argument slice. */
export function xarCppTrimSpacesL(s: unknown, i: unknown, n: unknown): unknown {
  if (((i < n) && (al_at(s, i) === 32n))) {
    return xarCppTrimSpacesL(s, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/** Strip trailing ASCII spaces from a template argument slice. */
export function xarCppTrimSpacesR(s: unknown, i: unknown, lo: unknown): unknown {
  if (((i > lo) && (al_at(s, al_wrap((i - 1n))) === 32n))) {
    return xarCppTrimSpacesR(s, al_wrap((i - 1n)), lo);
  } else {
    return i;
  }
}

/** Trim ASCII spaces around a C++20 type argument string. */
export function xarCppTrimSpaces(s: unknown): unknown {
  const n = al_len(s);
  const lo = xarCppTrimSpacesL(s, 0n, n);
  const hi = xarCppTrimSpacesR(s, n, lo);
  if (((lo === 0n) && (hi === n))) {
    return s;
  } else {
    return al_sub(s, lo, hi);
  }
}

/** Extract the list of top-level template argument strings from `"<T1, T2>"`. */
export function xarCppSplitTargs(targsStr: unknown): unknown {
  const n = al_len(targsStr);
  if (((n >= 2n) && (al_at(targsStr, 0n) === 60n) && (al_at(targsStr, al_wrap((n - 1n))) === 62n))) {
    return xarCppSplitTargsLoop(targsStr, 1n, al_wrap((n - 1n)), 1n, 0n, null);
  } else {
    return null;
  }
}

/** Extract element type strings from a `std::tuple<T1, T2, ...>` string, or `nil` if not a tuple. */
export function xarCppTupleElemTys(tyRes: unknown): unknown {
  if ((stringp(tyRes) && (al_len(tyRes) > 12n) && al_truthy(stringEqAt(tyRes, 0n, "std::tuple<")))) {
    return xarCppSplitTargs(al_sub(tyRes, 10n, al_len(tyRes)));
  } else {
    return null;
  }
}

/** Return true when `stbl` indicates we are currently emitting inside a function or lambda body (so local captures are legal). */
export function xarCppInFnP(stbl: unknown): unknown {
  return (al_bool((!(stbl === null))) && al_bool((!(stbl.get("__cpp_in_fn") === null))));
}

/** Return `"[&]"` inside a function/lambda body and `"[]"` at namespace scope (C++20 forbids capture-defaults on non-local lambdas). */
export function xarCppCapRef(stbl: unknown): unknown {
  if (al_truthy(xarCppInFnP(stbl))) {
    return "[&]";
  } else {
    return "[]";
  }
}

/** Return `"[=]"` inside a function/lambda body and `"[]"` at namespace scope for escaping closures and futures. */
export function xarCppCapVal(stbl: unknown): unknown {
  if (al_truthy(xarCppInFnP(stbl))) {
    return "[=]";
  } else {
    return "[]";
  }
}

/** Return `stbl` marked with `__cpp_in_fn = t` for rendering inside a function or lambda body. */
export function xarCppStblInFn(stbl: unknown): unknown {
  return mapPut(((stbl === null) ? new Map() : stbl), "__cpp_in_fn", true);
}

/** Test whether raw symbol string `s` is a self-evaluating Alien keyword symbol (`:code`, `:ok`, etc.). */
export function xarCppKeywordSymP(s: unknown): unknown {
  return (stringp(s) && (al_bool((al_len(s) >= 2n)) && al_bool((al_at(s, 0n) === 58n))));
}

/** Render an integer literal for C++20 as exact `int64_t{...}` (never 32-bit `int`), wrapping values outside 64-bit range in `al_big_int("...")`. */
export function xarCppIntLit(q: unknown): unknown {
  if (((q > 9223372036854775807n) || (q < -9223372036854775808n))) {
    return ("al_big_int(\"" + al_str(q) + "\")");
  } else if ((q === -9223372036854775808n)) {
    return "int64_t{-9223372036854775807LL-1}";
  } else if (((q > 2147483647n) || (q < -2147483648n))) {
    return ("int64_t{" + al_str(q) + "LL}");
  } else {
    return ("int64_t{" + al_str(q) + "}");
  }
}

/** Render an f64 literal for C++20, mapping NaN and +/-Inf to `al_nan()` and `al_inf(...)`. */
export function xarCppF64Lit(x: unknown): unknown {
  const t0 = al_str(x);
  if ((!(x === x))) {
    return "al_nan()";
  } else if (al_equal(t0, "inf")) {
    return "al_inf(1.0)";
  } else if (al_equal(t0, "-inf")) {
    return "al_inf(-1.0)";
  } else {
    return t0;
  }
}

/** Fold reversed element expressions into nested `al_cons(...)` calls to preserve dotted list tails in C++20. */
export function xarCppFoldCons(ritems: unknown, tailStr: unknown): unknown {
  if ((ritems === null)) {
    return tailStr;
  } else {
    return xarCppFoldCons(tail(ritems), ("al_cons(" + head(ritems) + ", " + tailStr + ")"));
  }
}

/** Render a quoted list as a readable C++20 `sexp(...)` AST builder expression, or `al_cons` for dotted tails. */
export function xarCppRenderQuoteList(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return xarFmtDelim("sexp(", ")", reverse(acc), "  ", null, 88n);
  } else if ((pairp(xs) && (!(symbolp(head(xs)) && al_eq(head(xs), sym("__xa_vec_lit")))))) {
    return xarCppRenderQuoteList(tail(xs), cons(xarCppRenderQuote(head(xs)), acc));
  } else {
    return xarCppFoldCons(acc, xarCppRenderQuote(xs));
  }
}

/** Render quoted Alien data into clean C++20 literals (`nullptr`, `true`, `al_sym`, `sexp(...)`, or `al_cons`). */
export function xarCppRenderQuote(q: unknown): unknown {
  if ((q === null)) {
    return "nullptr";
  } else if (al_eq(q, true)) {
    return "true";
  } else if (numberp(q)) {
    return xarCppIntLit(q);
  } else if (f64p(q)) {
    return xarCppF64Lit(q);
  } else if (stringp(q)) {
    return xarCppEscapeStr(q);
  } else if (symbolp(q)) {
    return ("al_sym(" + xarCppEscapeStr(al_str(q)) + ")");
  } else if (vecp(q)) {
    return xarCppRenderQuoteList(xarVecToList(q), null);
  } else if (pairp(q)) {
    if ((symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit")))) {
      return xarCppRenderQuoteList(tail(q), null);
    } else {
      return xarCppRenderQuoteList(q, null);
    }
  } else {
    return xarCppEscapeStr(formatSexp(q));
  }
}

/** Render a quasiquoted list via `sexp(...)` or `al_cons` chains while threading quasiquote nesting depth. */
export function xarCppRenderQqList(xs: unknown, env: unknown, stbl: unknown, depth: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return xarFmtDelim("sexp(", ")", reverse(acc), "  ", null, 88n);
  } else if (pairp(xs)) {
    return xarCppRenderQqList(tail(xs), env, stbl, depth, cons(xarCppRenderQq(head(xs), env, stbl, depth), acc));
  } else {
    return xarCppFoldCons(acc, xarCppRenderQq(xs, env, stbl, depth));
  }
}

/** Render a quasiquoted template into C++20 expressions while tracking nesting depth. */
export function xarCppRenderQq(q: unknown, env: unknown, stbl: unknown, depth: unknown): unknown {
  if ((q === null)) {
    return "nullptr";
  } else if (al_eq(q, true)) {
    return "true";
  } else if (numberp(q)) {
    return xarCppIntLit(q);
  } else if (f64p(q)) {
    return xarCppF64Lit(q);
  } else if (stringp(q)) {
    return xarCppEscapeStr(q);
  } else if (symbolp(q)) {
    return ("al_sym(" + xarCppEscapeStr(al_str(q)) + ")");
  } else if (vecp(q)) {
    return xarCppRenderQqList(xarVecToList(q), env, stbl, depth, null);
  } else if (pairp(q)) {
    if ((symbolp(head(q)) && al_eq(head(q), sym("unquote")) && pairp(tail(q)))) {
      if ((depth === 1n)) {
        return ("al_unquote(" + xarCppRenderExpr(head(tail(q)), env, stbl) + ")");
      } else {
        return ("sexp(al_sym(\"unquote\"), " + xarCppRenderQq(head(tail(q)), env, stbl, al_wrap((depth - 1n))) + ")");
      }
    } else if ((symbolp(head(q)) && al_eq(head(q), sym("unquote-splicing")) && pairp(tail(q)))) {
      if ((depth === 1n)) {
        return ("al_unquote_splice(" + xarCppRenderExpr(head(tail(q)), env, stbl) + ")");
      } else {
        return ("sexp(al_sym(\"unquote-splicing\"), " + xarCppRenderQq(head(tail(q)), env, stbl, al_wrap((depth - 1n))) + ")");
      }
    } else if ((symbolp(head(q)) && al_eq(head(q), sym("quasiquote")) && pairp(tail(q)))) {
      return ("sexp(al_sym(\"quasiquote\"), " + xarCppRenderQq(head(tail(q)), env, stbl, al_wrap((depth + 1n))) + ")");
    } else if ((symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit")))) {
      return xarCppRenderQqList(tail(q), env, stbl, depth, null);
    } else {
      return xarCppRenderQqList(q, env, stbl, depth, null);
    }
  } else {
    return xarCppEscapeStr(formatSexp(q));
  }
}

/** Parenthesize a C++20 subexpression when needed so unary operators, member access, or calls bind safely. */
export function xarCppWrapRecv(s: unknown): unknown {
  const n = al_len(s);
  if ((n === 0n)) {
    return "nullptr";
  } else {
    const c0 = al_at(s, 0n);
    const c1 = al_at(s, -1n);
    if (((c0 === 45n) ||
      (c0 === 33n) ||
      (c0 === 126n) ||
      (al_truthy(xarStrContainsP(s, " ")) &&
        (!((c0 === 40n) && (c1 === 41n))) &&
        (!((c0 === 91n) && (c1 === 93n)))))) {
      return ("(" + s + ")");
    } else {
      return s;
    }
  }
}

/** Check whether an expression statically yields C++20 `bool` (including `string-eq-at`, `mapp`, `futurep`, and prescanned `-> bool` calls). */
export function xarCppStaticBoolP(expr: unknown, env: unknown, stbl: unknown): unknown {
  if (al_truthy(xarStaticBoolP(expr, env))) {
    return al_bool((!(pairp(expr) &&
      symbolp(head(expr)) &&
      al_equal(al_str(head(expr)), "or") &&
      (tail(expr) === null))));
  } else if ((!(pairp(expr) && symbolp(head(expr))))) {
    return null;
  } else {
    const hn = al_str(head(expr));
    const local = al_bool((!(xarEnvRmap(env).get(hn) === null)));
    if (((!al_truthy(local)) &&
      (al_equal(hn, "string-eq-at") ||
        al_equal(hn, "mapp") ||
        al_equal(hn, "listp") ||
        al_equal(hn, "futurep") ||
        al_equal(hn, "pidp") ||
        al_equal(hn, "fnp") ||
        al_equal(hn, "!=") ||
        al_equal(hn, "fx!=") ||
        al_equal(hn, "f64!=") ||
        al_equal(hn, "/=")))) {
      return true;
    } else if (((!(stbl === null)) && (!(stbl.get("__cpp_fn_bool") === null)))) {
      const bfns = stbl.get("__cpp_fn_bool");
      const cm = xarEnvCurmod(env);
      const low = stringDowncase(hn);
      return ((al_bool((!(cm === null))) && al_bool(bfns.has((cm + "/" + low)))) || al_bool(bfns.has(low)));
    } else {
      return null;
    }
  }
}

/** Check whether every expression in a list statically yields C++20 `bool`. */
export function xarCppAllStaticBoolP(xs: unknown, env: unknown, stbl: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xarCppStaticBoolP(head(xs), env, stbl))) {
    return xarCppAllStaticBoolP(tail(xs), env, stbl);
  } else {
    return null;
  }
}

/** Return true iff an Alien type expression resolves through aliases and optional `?` to a `list` type. */
export function xarCppAlienTyIsListP(ty: unknown, env: unknown, stbl: unknown): unknown {
  const t1 = xarCanonOrNilTy(xarExpandTyAlias(ty, env, stbl, 8n));
  if (symbolp(t1)) {
    const [_b, nm] = xarStripBang(stringDowncase(al_str(t1)));
    return al_equal(nm, "list");
  } else if ((pairp(t1) && symbolp(head(t1)))) {
    const [_b, hn] = xarStripBang(stringDowncase(al_str(head(t1))));
    if (al_equal(hn, "list")) {
      return true;
    } else if ((al_equal(hn, "?") && pairp(tail(t1)))) {
      return xarCppAlienTyIsListP(head(tail(t1)), env, stbl);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Return true iff an Alien expression statically yields a `list`-typed value (distinct from `vec`/`pvec`). */
export function xarCppExprIsListP(expr: unknown, env: unknown, stbl: unknown): unknown {
  if ((stbl === null)) {
    return null;
  } else if ((expr === null)) {
    return null;
  } else if (symbolp(expr)) {
    const nm = xarCppEnvLookup(al_str(expr), env, stbl);
    return al_bool((!(stbl.get(("__cpp_is_list_" + nm)) === null)));
  } else if ((pairp(expr) && symbolp(head(expr)))) {
    const hn = al_str(head(expr));
    const args = tail(expr);
    const n = xarProperListLen(args);
    const local = al_bool((!(xarEnvRmap(env).get(hn) === null)));
    if (((!al_truthy(local)) && al_equal(hn, "list"))) {
      return true;
    } else if (((!al_truthy(local)) && (al_equal(hn, "map-keys") || al_equal(hn, "map-vals")) && (n === 1n))) {
      return true;
    } else if (((!al_truthy(local)) &&
      (al_equal(hn, "cdr") || al_equal(hn, "cddr") || al_equal(hn, "cdar") || al_equal(hn, "reverse")) &&
      (n === 1n))) {
      return xarCppExprIsListP(head(args), env, stbl);
    } else if (((!al_truthy(local)) && al_equal(hn, "cons") && (n === 2n))) {
      return xarCppExprIsListP(head(tail(args)), env, stbl);
    } else if (((!al_truthy(local)) && al_equal(hn, "append") && (n >= 2n))) {
      return xarCppExprIsListP(head(args), env, stbl);
    } else if (((!al_truthy(local)) && al_equal(hn, "if") && (n >= 2n))) {
      const th = head(tail(args));
      const el = ((n >= 3n) ? head(tail(tail(args))) : null);
      return al_or(
        (
          al_truthy(xarCppExprIsListP(th, env, stbl))
            ? ((el === null) ? true : xarCppExprIsListP(el, env, stbl))
            : null
        ),
        () => ((th === null) ? xarCppExprIsListP(el, env, stbl) : null)
      );
    } else {
      const lfns = stbl.get("__cpp_fn_list");
      if ((lfns === null)) {
        return null;
      } else {
        const cm = xarEnvCurmod(env);
        const low = stringDowncase(hn);
        return ((al_bool((!(cm === null))) && al_bool(lfns.has((cm + "/" + low)))) || al_bool(lfns.has(low)));
      }
    }
  } else {
    return null;
  }
}

/** Render each operand of a boolean `and`/`or` condition into C++20 boolean expressions. */
export function xarCppRenderCondList(xs: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xarCppRenderCondList(tail(xs), env, stbl, cons(xarCppRenderCond(head(xs), env, stbl), acc));
  }
}

/** Render an expression in C++20 boolean context using native `!`/`&&`/`||` and `al_truthy(...)` when non-boolean. */
export function xarCppRenderCond(expr: unknown, env: unknown, stbl: unknown): unknown {
  const hn = ((pairp(expr) && symbolp(head(expr))) ? al_str(head(expr)) : "");
  const local = al_bool((!(xarEnvRmap(env).get(hn) === null)));
  const args = (pairp(expr) ? tail(expr) : null);
  const n = xarProperListLen(args);
  if ((expr === null)) {
    return "false";
  } else if (((!al_truthy(local)) && al_equal(hn, "not") && (n === 1n))) {
    return ("(!" + xarCppWrapRecv(xarCppRenderCond(head(args), env, stbl)) + ")");
  } else if (((!al_truthy(local)) && al_equal(hn, "and") && (n === 0n))) {
    return "true";
  } else if (((!al_truthy(local)) && al_equal(hn, "or") && (n === 0n))) {
    return "false";
  } else if (((!al_truthy(local)) && al_truthy(xarStrEq2(hn, "and", "or")) && (n === 1n))) {
    return xarCppRenderCond(head(args), env, stbl);
  } else if (((!al_truthy(local)) && al_truthy(xarStrEq2(hn, "and", "or")) && (n >= 2n))) {
    return xarFmtBinChain(
      xarCppRenderCondList(args, env, stbl, null),
      (al_equal(hn, "and") ? "&&" : "||"),
      "  ",
      92n
    );
  } else {
    const s = xarCppRenderExpr(expr, env, stbl);
    if ((al_truthy(xarCppStaticBoolP(expr, env, stbl)) ||
      (symbolp(expr) && (!(stbl === null)) && al_equal(stbl.get(("__cpp_ltype_" + s)), "bool")))) {
      return s;
    } else if (al_truthy(xarCppExprIsListP(expr, env, stbl))) {
      return ("(!al_list_empty(" + s + "))");
    } else {
      return ("al_truthy(" + s + ")");
    }
  }
}

/** Render value-producing `and`/`or` in C++20, using native `&&`/`||` when statically boolean and lazy `al_and`/`al_or` otherwise. */
export function xarCppRenderAndor(hn: unknown, args: unknown, env: unknown, stbl: unknown): unknown {
  const n = xarProperListLen(args);
  if ((n === 0n)) {
    if (al_equal(hn, "and")) {
      return "true";
    } else {
      return "nullptr";
    }
  } else if ((n === 1n)) {
    return xarCppRenderExpr(head(args), env, stbl);
  } else if (al_truthy(xarCppAllStaticBoolP(args, env, stbl))) {
    const vals = xarCppRenderExprList(args, env, stbl, null);
    return xarFmtBinChain(vals, (al_equal(hn, "and") ? "&&" : "||"), "  ", 92n);
  } else {
    const cap = xarCppCapRef(stbl);
    const stblIn = xarCppStblInFn(stbl);
    const firstS = xarCppRenderExpr(head(args), env, stbl);
    const restS = xarCppRenderAndor(hn, tail(args), env, stblIn);
    const fn = (al_equal(hn, "and") ? "al_and" : "al_or");
    const inline = (fn + "(" + firstS + ", " + cap + "() -> AlVal { return " + restS + "; })");
    if (((al_len(inline) <= 92n) && (stringFind(inline, "\n", 0n) < 0n))) {
      return inline;
    } else {
      return (fn + "(\n  " + xarIndentCont(firstS, "  ") + ",\n  " + cap + "() -> AlVal {\n    return " + xarIndentCont(restS, "    ") + ";\n  }\n)");
    }
  }
}

/** Map Alien arithmetic, bitwise, and comparison primitives to their corresponding C++20 infix operator tokens. */
export function xarCppInfixOp(hn: unknown): unknown {
  if ((al_equal(hn, "+") || al_equal(hn, "fx+") || al_equal(hn, "f64+"))) {
    return "+";
  } else if ((al_equal(hn, "-") || al_equal(hn, "fx-") || al_equal(hn, "f64-"))) {
    return "-";
  } else if ((al_equal(hn, "*") || al_equal(hn, "fx*") || al_equal(hn, "f64*"))) {
    return "*";
  } else if ((al_equal(hn, "/") || al_equal(hn, "fx/") || al_equal(hn, "f64/"))) {
    return "/";
  } else if ((al_equal(hn, "mod") || al_equal(hn, "fxmod") || al_equal(hn, "rem") || al_equal(hn, "%"))) {
    return "%";
  } else if ((al_equal(hn, "fxand") || al_equal(hn, "bit-and"))) {
    return "&";
  } else if ((al_equal(hn, "fxor") || al_equal(hn, "bit-or"))) {
    return "|";
  } else if ((al_equal(hn, "fxxor") || al_equal(hn, "bit-xor"))) {
    return "^";
  } else if ((al_equal(hn, "fxshl") || al_equal(hn, "shl") || al_equal(hn, "bit-shl"))) {
    return "<<";
  } else if ((al_equal(hn, "fxshr") || al_equal(hn, "shr") || al_equal(hn, "bit-shr"))) {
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
  } else if ((al_equal(hn, "!=") || al_equal(hn, "fx!=") || al_equal(hn, "f64!=") || al_equal(hn, "/="))) {
    return "!=";
  } else {
    return null;
  }
}

/** Check whether a C++20 infix operator is a comparison requiring chained `&&` expansion for 3+ operands. */
export function xarCppCmpOpP(op: unknown): unknown {
  return (
    al_equal(op, "<") ||
    (
      al_equal(op, "<=") ||
      (al_equal(op, ">") || (al_equal(op, ">=") || (al_equal(op, "==") || al_equal(op, "!="))))
    )
  );
}

/** Check whether every AST argument in a list is a side-effect-free atom (literal or symbol). */
export function xarCppAllAtomsP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    return null;
  } else if (al_truthy((() => {
    const a = head(xs);
    return (
      al_bool((a === null)) ||
      (al_eq(a, true) || (numberp(a) || (f64p(a) || (stringp(a) || symbolp(a)))))
    );
  })())) {
    return xarCppAllAtomsP(tail(xs));
  } else {
    return null;
  }
}

/** Expand variadic Alien comparisons into pairwise C++20 `&&` conjunctions. */
export function xarCppRenderCmpChain(op: unknown, vals: unknown, acc: unknown): unknown {
  if (((vals === null) || (tail(vals) === null))) {
    return ("(" + stringJoin(reverse(acc), " && ") + ")");
  } else {
    return xarCppRenderCmpChain(op, tail(vals), cons(("(" + head(vals) + " " + op + " " + head(tail(vals)) + ")"), acc));
  }
}

/** Bind each operand of a 3+ arg comparison once into `xar_cN` temporaries so non-trivial operands are never evaluated twice. */
export function xarCppCmpBindLoop(vals: unknown, idx: unknown, env: unknown, accDecls: unknown, accNms: unknown): unknown {
  if ((vals === null)) {
    return [bytesConcat(reverse(accDecls)), reverse(accNms)];
  } else {
    const [nm, env2] = xarCppEnvAlloc(stringToSymbol(("xar_c" + al_str(idx))), env);
    return xarCppCmpBindLoop(tail(vals), al_wrap((idx + 1n)), env2, cons(("const auto " + nm + " = " + head(vals) + "; "), accDecls), cons(nm, accNms));
  }
}

/** Render a 3+ operand comparison, evaluating non-trivial operands once inside a single-eval IIFE. */
export function xarCppRenderCmpChainSafe(op: unknown, args: unknown, vals: unknown, env: unknown, stbl: unknown): unknown {
  if (al_truthy(xarCppAllAtomsP(args))) {
    return xarCppRenderCmpChain(op, vals, null);
  } else {
    const [decls, nms] = xarCppCmpBindLoop(vals, 0n, env, null, null);
    return (xarCppCapRef(stbl) + "() -> bool { " + decls + "return " + xarCppRenderCmpChain(op, nms, null) + "; }()");
  }
}

/** Render an Alien infix call in C++20 with UB-free floored `al_div`/`al_mod`, masked `al_shl`/`al_shr`, unsigned-wrapping `fx*`, and single-eval comparisons. */
export function xarCppRenderInfix(hn: unknown, args: unknown, env: unknown, stbl: unknown): unknown {
  const op = xarCppInfixOp(hn);
  const n = xarProperListLen(args);
  if ((n === 0n)) {
    if ((al_equal(hn, "+") || al_equal(hn, "fx+"))) {
      return "int64_t{0}";
    } else if (al_equal(hn, "f64+")) {
      return "0.0";
    } else if ((al_equal(hn, "*") || al_equal(hn, "fx*"))) {
      return "int64_t{1}";
    } else if (al_equal(hn, "f64*")) {
      return "1.0";
    } else {
      return (xarCppSanitizeIdent(hn, xarEnvKw(env)) + "()");
    }
  } else if ((n === 1n)) {
    const a0 = xarCppRenderExpr(head(args), env, stbl);
    if (al_equal(hn, "f64-")) {
      return ("(-" + xarCppWrapRecv(a0) + ")");
    } else if (al_equal(hn, "fx-")) {
      return ("al_fx_neg(" + a0 + ")");
    } else if (al_equal(hn, "-")) {
      return ("al_neg(" + a0 + ")");
    } else if ((al_equal(hn, "+") ||
      al_equal(hn, "fx+") ||
      al_equal(hn, "f64+") ||
      al_equal(hn, "*") ||
      al_equal(hn, "fx*") ||
      al_equal(hn, "f64*"))) {
      return a0;
    } else {
      return (xarCppSanitizeIdent(hn, xarEnvKw(env)) + "(" + a0 + ")");
    }
  } else if (al_equal(hn, "/")) {
    const vals = xarCppRenderExprList(args, env, stbl, null);
    return xarRenderHelperFold("al_div", tail(vals), head(vals));
  } else if (al_equal(hn, "fx/")) {
    const vals = xarCppRenderExprList(args, env, stbl, null);
    return xarRenderHelperFold("al_fx_div", tail(vals), head(vals));
  } else if ((al_equal(hn, "mod") || al_equal(hn, "fxmod") || al_equal(hn, "%"))) {
    const vals = xarCppRenderExprList(args, env, stbl, null);
    return xarRenderHelperFold("al_mod", tail(vals), head(vals));
  } else if ((al_equal(hn, "fxshl") || al_equal(hn, "shl") || al_equal(hn, "bit-shl"))) {
    const vals = xarCppRenderExprList(args, env, stbl, null);
    return xarRenderHelperFold("al_shl", tail(vals), head(vals));
  } else if ((al_equal(hn, "fxshr") || al_equal(hn, "shr") || al_equal(hn, "bit-shr"))) {
    const vals = xarCppRenderExprList(args, env, stbl, null);
    return xarRenderHelperFold("al_shr", tail(vals), head(vals));
  } else if (al_equal(hn, "fx+")) {
    const vals = xarCppRenderExprList(args, env, stbl, null);
    return xarRenderHelperFold("al_fx_add", tail(vals), head(vals));
  } else if (al_equal(hn, "fx-")) {
    const vals = xarCppRenderExprList(args, env, stbl, null);
    return xarRenderHelperFold("al_fx_sub", tail(vals), head(vals));
  } else if (al_equal(hn, "fx*")) {
    const vals = xarCppRenderExprList(args, env, stbl, null);
    return xarRenderHelperFold("al_fx_mul", tail(vals), head(vals));
  } else if ((al_truthy(xarCppCmpOpP(op)) && (n >= 3n))) {
    return xarCppRenderCmpChainSafe(op, args, xarCppRenderExprList(args, env, stbl, null), env, stbl);
  } else {
    const vals = xarCppRenderExprList(args, env, stbl, null);
    return ("(" + stringJoin(vals, (" " + op + " ")) + ")");
  }
}

/** Render a list of argument expressions into C++20 expression strings, tolerating improper tails. */
export function xarCppRenderExprList(xs: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if (pairp(xs)) {
    return xarCppRenderExprList(tail(xs), env, stbl, cons(xarCppRenderExpr(head(xs), env, stbl), acc));
  } else {
    return reverse(cons(xarCppRenderExpr(xs, env, stbl), acc));
  }
}

/** Pair alternating key/value C++20 expressions into `{k, v}` entries for a map initializer list. */
export function xarCppRenderMapPairs(vals: XarStrlist, acc: XarStrlist): XarStrlist {
  if ((vals === null)) {
    return reverse(acc);
  } else {
    const k = head(vals);
    const v = al_list_head_or(tail(vals), "nullptr");
    const rem = (pairp(tail(vals)) ? tail(tail(vals)) : null);
    return xarCppRenderMapPairs(rem, cons(("{" + k + ", " + v + "}"), acc));
  }
}

/** Render `(map k1 v1 ...)` as a C++20 `AlMap{{k1, v1}, ...}` initializer expression. */
export function xarCppRenderMapExpr(args: unknown, env: unknown, stbl: unknown): unknown {
  if ((args === null)) {
    return "AlMap{}";
  } else {
    const vals = xarCppRenderExprList(args, env, stbl, null);
    const pairs = xarCppRenderMapPairs(vals, null);
    return xarFmtDelim("AlMap{", "}", pairs, "  ", true, 88n);
  }
}

/** Resolve a C++20 ADT variant struct name, applying any `<Name>Variant` rename for colliding multi-variant ADTs. */
export function xarCppAdtVname(hn: unknown, env: unknown, stbl: unknown, kw: unknown): unknown {
  const [ak, _bk, _m, _tm] = xarResolveAdtVar(hn, env, stbl);
  const ren = (((!(ak === null)) && (!(stbl === null))) ? stbl.get(("__cpp_vrename_" + ak)) : null);
  if (stringp(ren)) {
    return ren;
  } else {
    return xarCppLookupPascal(hn, env, stbl, kw);
  }
}

/** Extract the `<T1, T2>` template argument suffix from an instantiated C++20 type string matching `adt-name<...>`. */
export function xarCppExtractTargs(tyStr: unknown, adtName: unknown): unknown {
  if ((stringp(tyStr) &&
    stringp(adtName) &&
    (al_len(tyStr) > al_len(adtName)) &&
    al_truthy(stringEqAt(tyStr, 0n, (adtName + "<"))))) {
    return al_sub(tyStr, al_len(adtName), al_len(tyStr));
  } else {
    return "";
  }
}

/** Return the unqualified trailing identifier after the last `::` in a C++20 qualified name. */
export function xarCppShortTypeName(s: unknown): unknown {
  if ((!stringp(s))) {
    return "";
  } else {
    const pos = xarCppLastColons(s, 0n, al_len(s), -1n);
    if ((pos < 0n)) {
      return s;
    } else {
      return al_sub(s, al_wrap((pos + 2n)), al_len(s));
    }
  }
}

/** Find the last `::` offset in string `s`, or -1 if absent. */
export function xarCppLastColons(s: unknown, i: unknown, n: unknown, last: unknown): unknown {
  if ((al_wrap((i + 1n)) >= n)) {
    return last;
  } else if (((al_at(s, i) === 58n) && (al_at(s, al_wrap((i + 1n))) === 58n))) {
    return xarCppLastColons(s, al_wrap((i + 2n)), n, i);
  } else {
    return xarCppLastColons(s, al_wrap((i + 1n)), n, last);
  }
}

/** Test whether C++20 type string `lt` matches `tname` (qualified or unqualified, optionally instantiated with `<...>`). */
export function xarCppTypeMatchesP(lt: unknown, tname: unknown): unknown {
  if ((!(stringp(lt) && stringp(tname)))) {
    return null;
  } else {
    const short = xarCppShortTypeName(tname);
    return (
      al_equal(lt, tname)
        ? true
        : al_or(
          ((al_len(lt) > al_len(tname)) ? stringEqAt(lt, 0n, (tname + "<")) : null),
          () => (
            al_equal(lt, short)
              ? true
              : ((al_len(lt) > al_len(short)) ? stringEqAt(lt, 0n, (short + "<")) : null)
          )
        )
    );
  }
}

/** Extract `<T1, ...>` from `lt` against either qualified `tname` or its unqualified short name. */
export function xarCppExtractTargsAny(lt: unknown, tname: unknown): unknown {
  const t1 = xarCppExtractTargs(lt, tname);
  if ((al_len(t1) > 0n)) {
    return t1;
  } else {
    return xarCppExtractTargs(lt, xarCppShortTypeName(tname));
  }
}

/** Build a default `<AlVal, ...>` template argument list of arity `n` for uninstantiated zero-field generic variants. */
export function xarCppDefaultTargsLoop(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return ("<" + stringJoin(acc, ", ") + ">");
  } else {
    return xarCppDefaultTargsLoop(al_wrap((n - 1n)), cons("AlVal", acc));
  }
}

/** Map generic ADT type parameter names (`tps`) to concrete C++20 type argument strings (`targs`). */
export function xarCppZipTmap(tps: unknown, targs: unknown, acc: unknown): unknown {
  if (((tps === null) || (targs === null))) {
    return acc;
  } else {
    return xarCppZipTmap(tail(tps), tail(targs), mapPut(acc, head(tps), head(targs)));
  }
}

/** Render ADT constructor field expressions while propagating substituted concrete field types into nested constructors and `if`s, preventing move-ctor hijacking on 1-field self-nested variants. */
export function xarCppRenderAdtFields(ctorHn: unknown, isUnary: unknown, args: unknown, ftys: unknown, tmap: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else if (pairp(args)) {
    const a = head(args);
    const ft = (pairp(ftys) ? head(ftys) : null);
    const remFt = (pairp(ftys) ? tail(ftys) : null);
    const expF = ((ft === null) ? null : ((symbolp(ft) && (!(tmap === null)) && tmap.has(stringDowncase(al_str(ft)))) ? tmap.get(stringDowncase(al_str(ft))) : ((!(tmap === null)) ? xarCppRenderTypeTp(ft, xarEnvKw(env), env, stbl, tmap) : xarCppRenderType(ft, xarEnvKw(env), env, stbl))));
    const s0 = (
      (stringp(expF) && (al_len(expF) > 0n))
        ? xarCppRenderTypedExpr(a, expF, env, stbl)
        : xarCppRenderExpr(a, env, stbl)
    );
    const s = (
      (al_truthy(isUnary) &&
        stringp(expF) &&
        (al_len(expF) > 0n) &&
        pairp(a) &&
        symbolp(head(a)) &&
        al_equal(al_str(head(a)), ctorHn))
        ? (expF + "(" + s0 + ")")
        : s0
    );
    return xarCppRenderAdtFields(ctorHn, null, tail(args), remFt, tmap, env, stbl, cons(s, acc));
  } else {
    return reverse(cons(xarCppRenderExpr(args, env, stbl), acc));
  }
}

/** Render an ADT variant constructor call as a C++20 aggregate brace initialization `Variant<T>{args...}`. */
export function xarCppRenderAdtLitTy(hn: unknown, args: unknown, env: unknown, stbl: unknown, expTy: unknown): unknown {
  const [ak, _bk, _m, _tm] = xarResolveAdtVar(hn, env, stbl);
  const kw = xarEnvKw(env);
  const vname0 = xarCppAdtVname(hn, env, stbl, kw);
  const adtTname = (((!(ak === null)) && (!(stbl === null))) ? stbl.get(("__cpp_vgeneric_" + ak)) : null);
  const tarity = (((!(ak === null)) && (!(stbl === null))) ? stbl.get(("__cpp_vtarity_" + ak)) : null);
  const targs0 = (
    (!(adtTname === null))
      ? xarCppExtractTargsAny(expTy, adtTname)
      : xarCppExtractTargsAny(expTy, vname0)
  );
  const vinfo = (((!(ak === null)) && (!(stbl === null))) ? stbl.get(("__cpp_vinfo_" + ak)) : null);
  const tmap = (
    ((!(vinfo === null)) && (al_len(targs0) > 0n))
      ? xarCppZipTmap(head(vinfo), xarCppSplitTargs(targs0), new Map())
      : null
  );
  const ftys = ((vinfo === null) ? null : tail(vinfo));
  const isU = (pairp(args) && al_bool((tail(args) === null)));
  const vals = (
    ((!(ftys === null)) && (!(args === null)))
      ? xarCppRenderAdtFields(hn, isU, args, ftys, tmap, env, stbl, null)
      : xarCppRenderExprList(args, env, stbl, null)
  );
  const targs = (
    ((al_len(targs0) === 0n) && (vals === null) && numberp(tarity) && (tarity > 0n))
      ? xarCppDefaultTargsLoop(tarity, null)
      : targs0
  );
  const vname = (vname0 + targs);
  if ((vals === null)) {
    return (vname + "{}");
  } else {
    return (vname + "{" + stringJoin(vals, ", ") + "}");
  }
}

/** Render an ADT variant constructor call as a C++20 aggregate literal without an expected type. */
export function xarCppRenderAdtLit(hn: unknown, args: unknown, env: unknown, stbl: unknown): unknown {
  return xarCppRenderAdtLitTy(hn, args, env, stbl, null);
}

/** Overlay a callee module's declared names into `env`'s unqualified import map so cross-module parameter types qualify properly. */
export function xarCppEnvForCalleeMod(env: unknown, calleeMod: unknown, stbl: unknown): unknown {
  if (((calleeMod === null) || (stbl === null) || al_equal(calleeMod, xarEnvCurmod(env)))) {
    return env;
  } else {
    const mdefs = stbl.get(("__mod_defs_" + calleeMod));
    if ((mdefs === null)) {
      return env;
    } else {
      const uq0 = (() => {
        const m = xarEnvUnqual(env);
        if ((m === null)) {
          return new Map();
        } else {
          return m;
        }
      })();
      const uq1 = xarEnvAddKeys(uq0, calleeMod, mapKeys(mdefs));
      return xarEnvWithMod(env, xarEnvCurmod(env), xarEnvAliases(env), uq1);
    }
  }
}

/** Test whether a type AST expression mentions any generic type parameter in `tpset` (so call sites never emit unbound callee type params). */
export function xarCppTyMentionsTpsetP(ty: unknown, tpset: unknown): unknown {
  if ((tpset === null)) {
    return null;
  } else if (symbolp(ty)) {
    const [_b, nm] = xarStripBang(stringDowncase(al_str(ty)));
    return al_bool(tpset.has(nm));
  } else if (pairp(ty)) {
    return al_or(xarCppTyMentionsTpsetP(head(ty), tpset), () => xarCppTyMentionsTpsetP(tail(ty), tpset));
  } else {
    return null;
  }
}

/** Render function call arguments in C++20 while propagating expected parameter types into `nil`, tuples, lists, and generic ADT constructors. */
export function xarCppRenderCallArgs(xs: unknown, ptys: unknown, calleeTpset: unknown, env: unknown, tyEnv: unknown, stbl: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if (pairp(xs)) {
    const a = head(xs);
    const et0 = (pairp(ptys) ? head(ptys) : null);
    const remPt = (pairp(ptys) ? tail(ptys) : null);
    const etHead = ((pairp(et0) && symbolp(head(et0))) ? stringDowncase(al_str(head(et0))) : "");
    const etIsTup = al_equal(etHead, "tuple");
    const nilGeneric = (
      (a === null)
        ? (
          (!(et0 === null))
            ? (
              al_truthy(xarCppTyMentionsTpsetP(et0, calleeTpset))
                ? ((al_equal(etHead, "list") ||
                  al_equal(etHead, "vec") ||
                  al_equal(etHead, "pvec") ||
                  al_equal(etHead, "map")) ? "{}" : (al_equal(etHead, "?") ? "std::nullopt" : null))
                : null
            )
            : null
        )
        : null
    );
    const et = (
      ((!(et0 === null)) &&
        (!al_truthy(etIsTup)) &&
        al_truthy(xarCppTyMentionsTpsetP(et0, calleeTpset)))
        ? null
        : et0
    );
    const etStr = ((et === null) ? null : xarCppRenderType(et, xarEnvKw(env), tyEnv, stbl));
    const s = (stringp(nilGeneric) ? nilGeneric : ((stringp(etStr) && (al_len(etStr) > 0n)) ? xarCppRenderTypedExpr(a, etStr, env, stbl) : xarCppRenderExpr(a, env, stbl)));
    return xarCppRenderCallArgs(tail(xs), remPt, calleeTpset, env, tyEnv, stbl, cons(s, acc));
  } else {
    return reverse(cons(xarCppRenderExpr(xs, env, stbl), acc));
  }
}

/** Check whether an expression produces a boxed `AlBox<T>` value (either a boxed struct accessor call or a local var with `AlBox<` type). */
export function xarCppExprIsBoxedP(arg: unknown, env: unknown, stbl: unknown): unknown {
  if ((stbl === null)) {
    return null;
  } else if (symbolp(arg)) {
    const s = xarCppEnvLookup(al_str(arg), env, stbl);
    const lt = stbl.get(("__cpp_ltype_" + s));
    return (
      stringp(lt)
        ? al_or(stringEqAt(lt, 0n, "AlBox<"), () => stringEqAt(lt, 0n, "std::shared_ptr<"))
        : null
    );
  } else if ((pairp(arg) && symbolp(head(arg)) && (xarProperListLen(tail(arg)) === 1n))) {
    const bx = stbl.get("__cpp_acc_boxed");
    const hn = al_str(head(arg));
    if (((bx === null) || (!(xarEnvRmap(env).get(hn) === null)))) {
      return null;
    } else {
      const [tmod, mem] = xarResolveModSym(hn, null, env, stbl);
      const low = (
        (!(tmod === null))
          ? (tmod + "/" + stringDowncase(mem))
          : (() => {
            const cm = xarEnvCurmod(env);
            const l0 = stringDowncase(hn);
            if (((!(cm === null)) && bx.has((cm + "/" + l0)))) {
              return (cm + "/" + l0);
            } else {
              return l0;
            }
          })()
      );
      return al_bool(bx.has(low));
    }
  } else {
    return null;
  }
}

/** Try to resolve a 1-arg `(struct-field x)` call into idiomatic C++20 member access `x.field` (or `x->field` for `AlBox<T>`). */
export function xarCppTryStructAcc(hn: unknown, arg: unknown, env: unknown, stbl: unknown): unknown {
  if (((stbl === null) || (!(xarEnvRmap(env).get(hn) === null)))) {
    return null;
  } else {
    const accs = stbl.get("__cpp_accs");
    if ((accs === null)) {
      return null;
    } else {
      const [tmod, mem] = xarResolveModSym(hn, null, env, stbl);
      const low = (
        (!(tmod === null))
          ? (tmod + "/" + stringDowncase(mem))
          : (() => {
            const cm = xarEnvCurmod(env);
            const l0 = stringDowncase(hn);
            if (((!(cm === null)) && accs.has((cm + "/" + l0)))) {
              return (cm + "/" + l0);
            } else {
              return l0;
            }
          })()
      );
      const fld = accs.get(low);
      if (stringp(fld)) {
        const op = (al_truthy(xarCppExprIsBoxedP(arg, env, stbl)) ? "->" : ".");
        return (xarCppWrapRecv(xarCppRenderExpr(arg, env, stbl)) + op + fld);
      } else {
        return null;
      }
    }
  }
}

/** Try to resolve a 1-arg `(struct-p x)` or `(variant-p x)` predicate call into `al_is<Type>(x)` with proper namespace qualification. */
export function xarCppTryTypePred(hn: unknown, arg: unknown, env: unknown, stbl: unknown): unknown {
  if (((stbl === null) || (!(xarEnvRmap(env).get(hn) === null)))) {
    return null;
  } else {
    const preds = stbl.get("__cpp_preds");
    if ((preds === null)) {
      return null;
    } else {
      const [tmod, mem] = xarResolveModSym(hn, null, env, stbl);
      const cm = xarEnvCurmod(env);
      const low = (
        (!(tmod === null))
          ? (tmod + "/" + stringDowncase(mem))
          : (() => {
            const l0 = stringDowncase(hn);
            if (((!(cm === null)) && preds.has((cm + "/" + l0)))) {
              return (cm + "/" + l0);
            } else {
              return l0;
            }
          })()
      );
      const entry = preds.get(low);
      if (pairp(entry)) {
        const pm = head(entry);
        const pshort = tail(entry);
        const tname = (
          ((pm === null) || ((!(cm === null)) && al_equal(cm, pm)))
            ? pshort
            : (xarCppFmtModPath(pm, xarEnvKw(env)) + "::" + pshort)
        );
        return ("al_is<" + tname + ">(" + xarCppRenderExpr(arg, env, stbl) + ")");
      } else {
        return null;
      }
    }
  }
}

/** Identify special form heads that local variables must not shadow as ordinary C++20 function calls. */
export function xarCppSpecialHeadP(hn: unknown): unknown {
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

/** Detect statement-like compound forms so expression contexts wrap them in an immediately invoked C++20 lambda. */
export function xarCppCompoundFormP(e: unknown): unknown {
  return (
    pairp(e)
      ? (
        symbolp(head(e))
          ? (() => {
            const hn = al_str(head(e));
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

/** Wrap a statement-oriented Alien form in an immediately invoked C++20 lambda returning `ret-ty` (`AlVal` or `std::tuple<AlVal, ...>`). */
export function xarCppRenderIifeRet(expr: unknown, retTy: unknown, multiRet: unknown, env: unknown, stbl: unknown): unknown {
  const cap = xarCppCapRef(stbl);
  const rmode = (al_truthy(multiRet) ? "ret-typed" : "ret");
  const stblAny = mapPut(xarCppStblInFn(stbl), "__cpp_cur_ret_ty", (al_truthy(multiRet) ? retTy : null));
  const bstr = xarCppRenderStmts([expr], rmode, 1n, env, stblAny, multiRet, null);
  return (cap + "() -> " + retTy + " {\n" + bstr + "}()");
}

/** Wrap a statement-oriented Alien form in an immediately invoked C++20 lambda (`[&]` locally, `[]` at namespace scope). */
export function xarCppRenderIife(expr: unknown, env: unknown, stbl: unknown): unknown {
  return xarCppRenderIifeRet(expr, "AlVal", null, env, stbl);
}

/** Check whether any `setq` inside `forms` mutates a symbol in `outer-rmap` that is not shadowed by `local-set`. */
export function xarCppMutatesOuterP(forms: unknown, outerRmap: unknown, localSet: unknown): unknown {
  if ((!pairp(forms))) {
    return null;
  } else if ((symbolp(head(forms)) &&
    (al_eq(head(forms), sym("quote")) || al_eq(head(forms), sym("quasiquote"))))) {
    return null;
  } else if ((symbolp(head(forms)) &&
    al_eq(head(forms), sym("setq")) &&
    pairp(tail(forms)) &&
    symbolp(head(tail(forms))))) {
    const nm = al_str(head(tail(forms)));
    if ((outerRmap.has(nm) && (!localSet.has(nm)))) {
      return true;
    } else {
      return xarCppMutatesOuterP(tail(tail(forms)), outerRmap, localSet);
    }
  } else {
    return al_or(
      xarCppMutatesOuterP(head(forms), outerRmap, localSet),
      () => xarCppMutatesOuterP(tail(forms), outerRmap, localSet)
    );
  }
}

/** Extract raw parameter name strings into a set for checking whether a lambda mutates outer captured variables. */
export function xarCppParamRawSet(ps: unknown, isMacro: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return acc;
  } else if ((pairp(ps) && symbolp(head(ps)) && al_equal(stringDowncase(al_str(head(ps))), "&rest"))) {
    if (pairp(tail(ps))) {
      const [sym_2, _ht, _ty, _hp, _pr] = xarSplitTypedParam(head(tail(ps)));
      if (symbolp(sym_2)) {
        return mapPut(acc, al_str(sym_2), true);
      } else {
        return acc;
      }
    } else {
      return acc;
    }
  } else if (pairp(ps)) {
    const [sym_2, _ht, _ty, _hp, _pr] = xarSplitTypedParam(head(ps));
    return xarCppParamRawSet(tail(ps), isMacro, (symbolp(sym_2) ? mapPut(acc, al_str(sym_2), true) : acc));
  } else if (symbolp(ps)) {
    return mapPut(acc, al_str(ps), true);
  } else {
    return acc;
  }
}

/** Render a `(lambda ((x T) y) [-> RetType] body...)` form as a C++20 `[=](...)` lambda (`[]` at namespace scope, `[&]` only when mutating outer vars via `setq`). */
export function xarCppRenderLambdaExpr(params: unknown, rest: unknown, env: unknown, stbl: unknown): unknown {
  const [hasRet, rawRet, body] = xarSplitDefunBody(rest);
  const [pnames, ptypes, hasRest, _preqs, _uniqs, env2] = xarCppBindParams(params, null, env, stbl);
  const [retTyExpr, _hrp, _rpred] = (
  al_truthy(hasRet)
    ? xarSplitRetRefinementTp(rawRet, stbl, xarEffTpset(null, stbl), xarEnvToModCtx(env))
    : [null, null, null]
);
  const kw = xarEnvKw(env);
  const b1 = ((body === null) ? [null] : body);
  const muts0 = ((stbl === null) ? null : stbl.get("__cpp_muts"));
  const lamMuts = ((muts0 === null) ? xarCppCollectMuts(b1, new Map()) : muts0);
  const pmSet = ((params === null) ? null : xarCppParamRawSet(params, null, new Map()));
  const needRef = (
    al_truthy(xarCppInFnP(stbl))
      ? (
        (!(lamMuts === null))
          ? (
            (al_len(mapKeys(lamMuts)) > 0n)
              ? xarCppMutatesOuterP(b1, xarEnvRmap(env), ((pmSet === null) ? new Map() : pmSet))
              : null
          )
          : null
      )
      : null
  );
  const cap = ((!al_truthy(xarCppInFnP(stbl))) ? "[]" : (al_truthy(needRef) ? "[&]" : "[=]"));
  const usedSyms = ((pmSet === null) ? new Map() : xarCppCollectFormRefsIn(b1, pmSet, new Map()));
  const pstr = xarCppFmtParamsDef(pnames, ptypes, params, hasRest, usedSyms, null);
  const multiRet = (al_truthy(hasRet) ? xarCppMultiRetTyP(retTyExpr) : null);
  const retAnn = (al_truthy(hasRet) ? xarCppRenderRetTypeTp(retTyExpr, kw, env2, stbl, null) : "AlVal");
  const retMode = ((al_equal(retAnn, "AlVal") || (al_len(retAnn) === 0n)) ? "ret" : "ret-typed");
  const stblFn0 = xarCppRecordParamTypes(pnames, ptypes, xarCppStblInFn(stbl));
  const stblFn = xarCppRecordParamLists(pnames, params, null, env2, stblFn0);
  const stblM = mapPut(stblFn, "__cpp_muts", ((al_len(mapKeys(lamMuts)) === 0n) ? null : lamMuts));
  const stblBody = (
    (al_equal(retMode, "ret-typed") && (!al_truthy(multiRet)))
      ? mapPut(stblM, "__cpp_cur_ret_ty", retAnn)
      : mapPut(stblM, "__cpp_cur_ret_ty", null)
  );
  const bstr = xarCppRenderStmts(b1, retMode, 1n, env2, stblBody, multiRet, null);
  return (cap + "(" + pstr + ") -> " + retAnn + " {\n" + bstr + "}");
}

/** Check whether an expression unconditionally yields `int64_t` regardless of operand types so matching `if` branches can emit bare `?:`. */
export function xarCppStaticIntExprP(e: unknown, env: unknown): unknown {
  if (numberp(e)) {
    return (al_bool((e <= 9223372036854775807n)) && al_bool((e >= -9223372036854775808n)));
  } else if ((pairp(e) && symbolp(head(e)))) {
    const hn = al_str(head(e));
    return (
      al_bool((xarEnvRmap(env).get(hn) === null)) &&
      (
        al_equal(hn, "len") ||
        (
          al_equal(hn, "string-length") ||
          (
            al_equal(hn, "vec-len") ||
            (
              al_equal(hn, "i64-vec-len") ||
              (
                al_equal(hn, "i32-vec-len") ||
                (
                  al_equal(hn, "u8-vec-len") ||
                  (
                    al_equal(hn, "string-find") ||
                    (
                      al_equal(hn, "bytes-find-byte") ||
                      (
                        al_equal(hn, "bytes-skip-ws") ||
                        (al_equal(hn, "bytes-u32-at") || (al_equal(hn, "int") || al_equal(hn, "f64->int")))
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

/** Infer a statically known non-`AlVal` C++20 type for `e` when guaranteed identical across branches (preventing `AlVal` ternary ambiguity). */
export function xarCppStaticTy(e: unknown, env: unknown, stbl: unknown): unknown {
  if (al_truthy(xarCppStaticIntExprP(e, env))) {
    return "int64_t";
  } else if (al_truthy(xarCppStaticBoolP(e, env, stbl))) {
    return "bool";
  } else if (f64p(e)) {
    return "double";
  } else if ((pairp(e) && al_eq(head(e), sym("quote")) && symbolp(head(tail(e))))) {
    return "AlSym";
  } else if ((symbolp(e) && (!(e === null)) && (!(al_eq(e, true))) && (!(stbl === null)))) {
    const lt = xarCppResolveAlias(stbl.get(("__cpp_ltype_" + xarCppEnvLookup(al_str(e), env, stbl))), env, stbl);
    if ((stringp(lt) &&
      (!(al_equal(lt, "AlVal"))) &&
      (!(al_equal(lt, "auto"))) &&
      (!(al_truthy(stringEqAt(lt, 0n, "AlBox<")))))) {
      return lt;
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Check whether two simple inline `if` branches have guaranteed-identical non-`AlVal` C++20 types safe for bare `?:`. */
export function xarCppTernarySameKindP(a: unknown, b: unknown, env: unknown, stbl: unknown): unknown {
  return (
    (stringp(a) && stringp(b))
      ? true
      : (() => {
        const ta = xarCppStaticTy(a, env, stbl);
        const tb = xarCppStaticTy(b, env, stbl);
        return (stringp(ta) && (stringp(tb) && al_equal(ta, tb)));
      })()
  );
}

/** Render each element of a `(vec ...)` expression using matching tuple element types when known. */
export function xarCppRenderTupleArgs(xs: unknown, etys: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if (pairp(xs)) {
    const et = (pairp(etys) ? head(etys) : null);
    const remEt = (pairp(etys) ? tail(etys) : null);
    const s = (
      (stringp(et) && (al_len(et) > 0n))
        ? xarCppRenderTypedExpr(head(xs), et, env, stbl)
        : xarCppRenderExpr(head(xs), env, stbl)
    );
    return xarCppRenderTupleArgs(tail(xs), remEt, env, stbl, cons(s, acc));
  } else {
    return reverse(cons(xarCppRenderExpr(xs, env, stbl), acc));
  }
}

/** Render a C++20 expression in typed value/return position, adapting `nil`, `bool`, strings, lists, tuples, pairs, optional narrowing, and generic ADT constructors. */
export function xarCppRenderTypedExpr(expr: unknown, rty: unknown, env: unknown, stbl: unknown): unknown {
  const rtyRes = xarCppResolveAlias(rty, env, stbl);
  const isOpt = (stringp(rtyRes) ? stringEqAt(rtyRes, 0n, "std::optional<") : null);
  const isVec = (stringp(rtyRes) ? stringEqAt(rtyRes, 0n, "std::vector<") : null);
  const isMap = (
    stringp(rtyRes)
      ? (al_equal(rtyRes, "AlMap") ? true : stringEqAt(rtyRes, 0n, "std::unordered_map<"))
      : null
  );
  const isPair = (stringp(rtyRes) ? stringEqAt(rtyRes, 0n, "std::pair<") : null);
  const tupEts = xarCppTupleElemTys(rtyRes);
  if (((expr === null) && al_truthy(isOpt))) {
    return "std::nullopt";
  } else if (((expr === null) && al_equal(rtyRes, "bool"))) {
    return "false";
  } else if (((expr === null) && (al_truthy(isVec) || al_truthy(isMap)))) {
    return "{}";
  } else if ((al_truthy(isMap) &&
    pairp(expr) &&
    symbolp(head(expr)) &&
    ((al_equal(al_str(head(expr)), "make-map") && (tail(expr) === null)) ||
      (al_equal(al_str(head(expr)), "map") && (tail(expr) === null))))) {
    return "{}";
  } else if ((al_equal(rtyRes, "bool") &&
    (!(pairp(expr) && symbolp(head(expr)) && al_truthy(xarCppCompoundFormP(expr)))))) {
    return xarCppRenderCond(expr, env, stbl);
  } else if (((!(tupEts === null)) &&
    pairp(expr) &&
    symbolp(head(expr)) &&
    al_truthy(xarStrEq2(al_str(head(expr)), "vec", "__xa_vec_lit")))) {
    const vals = xarCppRenderTupleArgs(tail(expr), tupEts, env, stbl, null);
    return xarFmtDelim("std::make_tuple(", ")", vals, "  ", null, 88n);
  } else if ((al_truthy(isPair) &&
    pairp(expr) &&
    symbolp(head(expr)) &&
    al_equal(al_str(head(expr)), "cons") &&
    (xarProperListLen(tail(expr)) === 2n))) {
    return (rty + "{" + xarCppRenderExpr(head(tail(expr)), env, stbl) + ", " + xarCppRenderExpr(head(tail(tail(expr))), env, stbl) + "}");
  } else if ((al_truthy(isVec) &&
    pairp(expr) &&
    symbolp(head(expr)) &&
    (al_equal(al_str(head(expr)), "list") ||
      al_equal(al_str(head(expr)), "vec") ||
      al_equal(al_str(head(expr)), "__xa_vec_lit")))) {
    const vals = xarCppRenderExprList(tail(expr), env, stbl, null);
    if ((vals === null)) {
      return (rty + "{}");
    } else {
      return xarFmtDelim((rty + "{"), "}", vals, "  ", true, 88n);
    }
  } else if ((al_equal(rtyRes, "std::string") &&
    pairp(expr) &&
    symbolp(head(expr)) &&
    al_equal(al_str(head(expr)), "if") &&
    (xarProperListLen(tail(expr)) >= 2n))) {
    const args = tail(expr);
    const aTh = head(tail(args));
    const aEl = (pairp(tail(tail(args))) ? head(tail(tail(args))) : null);
    const c = xarCppRenderCond(head(args), env, stbl);
    const th = xarCppRenderExpr(aTh, env, stbl);
    const el = (pairp(tail(tail(args))) ? xarCppRenderExpr(aEl, env, stbl) : "\"\"");
    if ((al_truthy(xarStrContainsP(c, "\n")) ||
      al_truthy(xarStrContainsP(th, "\n")) ||
      al_truthy(xarStrContainsP(el, "\n")) ||
      al_truthy(xarCppCompoundFormP(aTh)) ||
      al_truthy(xarCppCompoundFormP(aEl)))) {
      return xarCppRenderExpr(expr, env, stbl);
    } else {
      return ("(" + c + " ? al_str(" + th + ") : al_str(" + el + "))");
    }
  } else if ((stringp(rtyRes) &&
    (al_len(rtyRes) > 0n) &&
    pairp(expr) &&
    symbolp(head(expr)) &&
    al_truthy(xarAdtCtorHeadP(al_str(head(expr)), env, stbl)))) {
    return xarCppRenderAdtLitTy(al_str(head(expr)), tail(expr), env, stbl, rtyRes);
  } else if ((stringp(rtyRes) &&
    (al_len(rtyRes) > 0n) &&
    symbolp(expr) &&
    (xarEnvRmap(env).get(al_str(expr)) === null) &&
    al_truthy(xarAdtZeroFieldInP(expr, env, stbl)))) {
    return xarCppRenderAdtLitTy(al_str(expr), null, env, stbl, rtyRes);
  } else if ((symbolp(expr) && stringp(rtyRes) && (al_len(rtyRes) > 0n) && (!(stbl === null)))) {
    const v = xarCppRenderExpr(expr, env, stbl);
    const lt0 = xarCppBindingTy(v, stbl);
    const lt = xarCppResolveAlias(lt0, env, stbl);
    const rtyC = xarStripBlkCmts(rtyRes);
    const ltC = (stringp(lt) ? xarStripBlkCmts(lt) : null);
    if (((!al_truthy(isOpt)) &&
      (!(al_equal(rtyC, "AlVal"))) &&
      stringp(ltC) &&
      al_truthy(stringEqAt(ltC, 0n, "std::optional<")))) {
      if ((al_equal(ltC, "std::optional<>") || al_equal(ltC, ("std::optional<" + rtyC + ">")))) {
        return ("(*" + v + ")");
      } else {
        return ("al_narrow<" + rty + ">(" + v + ")");
      }
    } else if ((al_truthy(isVec) &&
      stringp(ltC) &&
      al_truthy(stringEqAt(ltC, 0n, "std::vector<")) &&
      (!(al_equal(ltC, rtyC))))) {
      return ("al_narrow<" + rty + ">(" + v + ")");
    } else if ((al_truthy(isOpt) &&
      stringp(ltC) &&
      ((al_truthy(stringEqAt(ltC, 0n, "std::optional<")) &&
          (!(al_equal(ltC, "std::optional<>"))) &&
          (!(al_equal(ltC, rtyC)))) ||
        al_equal(ltC, "AlVal") ||
        al_equal(ltC, "auto")))) {
      return ("al_narrow<" + rty + ">(" + v + ")");
    } else if ((al_equal(ltC, "auto") &&
      (!(al_equal(rtyC, "auto"))) &&
      (!(al_equal(rtyC, "void"))) &&
      (!(al_equal(rtyC, "AlVal"))))) {
      return ("al_narrow<" + rty + ">(" + v + ")");
    } else {
      return v;
    }
  } else {
    return xarCppRenderExpr(expr, env, stbl);
  }
}

/** Render a C++20 expression in tail return position, propagating the enclosing function's concrete return type. */
export function xarCppRenderRetExpr(expr: unknown, env: unknown, stbl: unknown): unknown {
  const rty = ((stbl === null) ? null : stbl.get("__cpp_cur_ret_ty"));
  const s = xarCppRenderTypedExpr(expr, rty, env, stbl);
  if (al_truthy(xarCppRetNeedsNarrowP(expr, rty, s, env, stbl))) {
    return ("al_narrow<" + rty + ">(" + s + ")");
  } else {
    return s;
  }
}

/**
 * Declared C++20 type of a bound name, preferring the `match`-visible local type and falling back to
 * the parameter type recorded for the dynamic `AlVal` bindings `match` deliberately skips.
 */
export function xarCppBindingTy(nm: unknown, stbl: unknown): unknown {
  if (((stbl === null) || (!stringp(nm)))) {
    return null;
  } else {
    const lt = stbl.get(("__cpp_ltype_" + nm));
    if (stringp(lt)) {
      return lt;
    } else {
      return stbl.get(("__cpp_vty_" + nm));
    }
  }
}

/**
 * True when a rendered C++20 type name is a declared alias of a closed union, so its spelling is an
 * `AlVal` whose scalar conversions are `explicit` even though the alias name hides that.
 */
export function xarCppDynAliasP(lt: unknown, stbl: unknown): unknown {
  return (
    stringp(lt)
      ? (
        (!(stbl === null))
          ? (() => {
            const tgt = stbl.get(("__type_target_" + stringDowncase(lt)));
            return (
              (!(tgt === null))
                ? (() => {
                  const c = xarCanonOrNilTy(tgt);
                  return al_or(
                    xarTyOptP(c),
                    () => (
                      pairp(c) &&
                      (
                        symbolp(head(c)) &&
                        (al_bool((!(head(c) === null))) && al_equal(stringDowncase(al_str(head(c))), "or"))
                      )
                    )
                  );
                })()
                : null
            );
          })()
          : null
      )
      : null
  );
}

/**
 * True when a tail `return <name>;` needs an explicit `al_narrow<R>` conversion: C++20 declares the
 * `AlVal` scalar conversions `explicit` and `std::optional<T>` never converts to `T` at all, so a
 * union or nullable binding that a preceding predicate test narrowed would not compile bare.
 */
export function xarCppRetNeedsNarrowP(expr: unknown, rty: unknown, s: unknown, env: unknown, stbl: unknown): unknown {
  return (
    stringp(rty)
      ? (
        (al_len(rty) > 0n)
          ? (
            (!(al_equal(rty, "auto")))
              ? (
                (!(al_equal(rty, "void")))
                  ? (
                    (!(al_truthy(stringEqAt(rty, 0n, "AlVal"))))
                      ? (
                        (!(expr === null))
                          ? (
                            symbolp(expr)
                              ? (
                                al_equal(s, xarCppEnvLookup(al_str(expr), env, stbl))
                                  ? (() => {
                                    const lt = xarCppBindingTy(s, stbl);
                                    return (
                                      stringp(lt)
                                        ? (
                                          (!(al_equal(lt, rty)))
                                            ? (
                                              al_equal(lt, "auto")
                                                ? true
                                                : al_or(
                                                  stringEqAt(lt, 0n, "AlVal"),
                                                  () => al_or(stringEqAt(lt, 0n, "std::optional<"), () => xarCppDynAliasP(lt, stbl))
                                                )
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
              )
              : null
          )
          : null
      )
      : null
  );
}

/**
 * Split rendered C++20 call arguments into `k` fixed leading arguments plus one braced
 * `{...}` tail, so a call to a variadic `&rest` function matches the single
 * `const std::vector<T>&` parameter its rendered signature declares.
 */
export function xarCppPackArgsLoop(vals: unknown, k: unknown, acc: unknown): unknown {
  if ((k <= 0n)) {
    return reverse(cons(("{" + stringJoin(vals, ", ") + "}"), acc));
  } else {
    return xarCppPackArgsLoop(tail(vals), al_wrap((k - 1n)), cons(head(vals), acc));
  }
}

/**
 * Pack a C++20 call's variadic tail, leaving the arguments untouched for fixed-arity callees and for
 * calls that supply fewer arguments than the callee's fixed parameters.
 */
export function xarCppPackArgs(vals: unknown, k: unknown): unknown {
  if (((k < 0n) || (xarProperListLen(vals) < k))) {
    return vals;
  } else {
    return xarCppPackArgsLoop(vals, k, null);
  }
}

/**
 * Render a call to a user-defined function, resolving the callee's prescanned parameter types (in
 * callee module scope) so bare ADT variant arguments and variadic `&rest` tails render against the
 * signature they target.
 */
export function xarCppRenderUserCall(hn: unknown, args: unknown, env: unknown, stbl: unknown): unknown {
  const fn = xarCppEnvLookup(hn, env, stbl);
  const ptmap = ((stbl === null) ? null : stbl.get("__cpp_fn_ptys"));
  const entry = (
    (ptmap === null)
      ? null
      : (() => {
        const cm = xarEnvCurmod(env);
        if (((bytesFindByte(hn, 0n, 47n) < 0n) &&
          al_truthy((() => {
            const uq = xarEnvUnqual(env);
            return (al_bool((uq === null)) || al_bool((!uq.has(stringDowncase(hn)))));
          })()))) {
          const low = stringDowncase(hn);
          const h1 = ((cm === null) ? null : ptmap.get((cm + "/" + low)));
          if ((!(h1 === null))) {
            return h1;
          } else {
            return ptmap.get(low);
          }
        } else {
          const [tmod, mem] = xarResolveModSym(hn, null, env, stbl);
          if ((!(tmod === null))) {
            return ptmap.get((tmod + "/" + stringDowncase(mem)));
          } else {
            const low = stringDowncase(hn);
            const h1 = ((cm === null) ? null : ptmap.get((cm + "/" + low)));
            if ((!(h1 === null))) {
              return h1;
            } else {
              return ptmap.get(low);
            }
          }
        }
      })()
  );
  const vals0 = (
    (entry === null)
      ? xarCppRenderExprList(args, env, stbl, null)
      : (() => {
        const tyEnv = xarCppEnvForCalleeMod(env, al_at(entry, 0n), stbl);
        return xarCppRenderCallArgs(args, al_at(entry, 2n), al_at(entry, 1n), env, tyEnv, stbl, null);
      })()
  );
  const vals = xarCppPackArgs(vals0, xarVarfnCallK(hn, env, stbl, "cpp"));
  return xarFmtDelim((fn + "("), ")", vals, "  ", null, 88n);
}

/** Render an indexed lookup (`at`/`vec-ref`/`nth`), emitting compile-time `al_at_c<K>(c)` for non-negative integer literals (supporting `std::tuple`). */
export function xarCppRenderIndexCall(fnDyn: unknown, cAst: unknown, iAst: unknown, env: unknown, stbl: unknown): unknown {
  const cs = xarCppRenderExpr(cAst, env, stbl);
  if ((numberp(iAst) && (iAst >= 0n) && (iAst <= 64n))) {
    return ("al_at_c<" + al_str(iAst) + ">(" + cs + ")");
  } else {
    return (fnDyn + "(" + cs + ", " + xarCppRenderExpr(iAst, env, stbl) + ")");
  }
}

/** Dispatch symbol-headed call expressions to C++20 special forms, infix operators, runtime helpers, ADT constructors, or function calls. */
export function xarCppRenderBuiltinExpr(expr: unknown, env: unknown, stbl: unknown): unknown {
  const hd = head(expr);
  const args = tail(expr);
  const hn = al_str(hd);
  const n = xarProperListLen(args);
  if (((!al_truthy(xarCppSpecialHeadP(hn))) && (!(xarEnvRmap(env).get(hn) === null)))) {
    return xarCppRenderUserCall(hn, args, env, stbl);
  } else if (al_equal(hn, "quote")) {
    if (pairp(args)) {
      return xarCppRenderQuote(head(args));
    } else {
      return "nullptr";
    }
  } else if (al_equal(hn, "quasiquote")) {
    if (pairp(args)) {
      return ("al_quasiquote(" + xarCppRenderQq(head(args), env, stbl, 1n) + ")");
    } else {
      return "nullptr";
    }
  } else if ((al_equal(hn, "unquote") && (n === 1n))) {
    return ("al_unquote(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "unquote-splicing") && (n === 1n))) {
    return ("al_unquote_splice(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if (al_equal(hn, "->>")) {
    return xarCppRenderExpr(xarDesugarThread(args, env), env, stbl);
  } else if (al_equal(hn, "__xa_vec_lit")) {
    return xarFmtDelim(
      "std::vector<AlVal>{",
      "}",
      xarCppRenderExprList(args, env, stbl, null),
      "  ",
      true,
      88n
    );
  } else if (al_truthy(xarStrEq2(hn, "and", "or"))) {
    return xarCppRenderAndor(hn, args, env, stbl);
  } else if ((al_equal(hn, "eq") && (n === 2n))) {
    return ("al_eq(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "equal") && (n === 2n))) {
    return ("al_equal(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_truthy(xarStrEq2(hn, "fxnot", "bit-not")) && (n === 1n))) {
    return ("(~" + xarCppWrapRecv(xarCppRenderExpr(head(args), env, stbl)) + ")");
  } else if (al_truthy(xarCppInfixOp(hn))) {
    return xarCppRenderInfix(hn, args, env, stbl);
  } else if ((al_equal(hn, "not") && (n === 1n))) {
    return xarCppRenderCond(expr, env, stbl);
  } else if ((al_equal(hn, "null") && (n === 1n))) {
    const arg = head(args);
    return ((al_truthy(xarCppExprIsListP(arg, env, stbl)) ? "al_list_empty(" : "al_is_null(") + xarCppRenderExpr(arg, env, stbl) + ")");
  } else if ((al_equal(hn, "if") && (n >= 2n))) {
    const aTh = head(tail(args));
    const aEl = ((n >= 3n) ? head(tail(tail(args))) : null);
    const c = xarCppRenderCond(head(args), env, stbl);
    const th = xarCppRenderExpr(aTh, env, stbl);
    const el = ((n >= 3n) ? xarCppRenderExpr(aEl, env, stbl) : "nullptr");
    if ((al_truthy(xarStrContainsP(c, "\n")) ||
      al_truthy(xarStrContainsP(th, "\n")) ||
      al_truthy(xarStrContainsP(el, "\n")) ||
      al_truthy(xarCppCompoundFormP(aTh)) ||
      al_truthy(xarCppCompoundFormP(aEl)))) {
      return xarCppRenderIife(expr, env, stbl);
    } else if (((n >= 3n) && al_truthy(xarCppTernarySameKindP(aTh, aEl, env, stbl)))) {
      return ("(" + c + " ? " + th + " : " + el + ")");
    } else {
      const cap = xarCppCapRef(stbl);
      return ("al_if(" + c + ", " + cap + "() { return " + th + "; }, " + cap + "() { return " + el + "; })");
    }
  } else if (((al_equal(hn, "at") ||
      al_equal(hn, "char-code-at") ||
      al_equal(hn, "byte") ||
      al_equal(hn, "elt")) &&
    (n === 2n))) {
    return xarCppRenderIndexCall("al_at", head(args), head(tail(args)), env, stbl);
  } else if ((al_equal(hn, "char-code") && (n === 1n))) {
    return ("al_at_c<0>(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "string-ref") && (n === 2n))) {
    return ("al_string_ref(" + xarCppRenderExpr(head(args), env, stbl) + ", " + xarCppRenderExpr(head(tail(args)), env, stbl) + ")");
  } else if ((al_equal(hn, "nth") && (n === 2n))) {
    return xarCppRenderIndexCall("al_nth", head(args), head(tail(args)), env, stbl);
  } else if (((al_equal(hn, "vec-ref") ||
      al_equal(hn, "pvec-ref") ||
      al_equal(hn, "xa-pvec-ref") ||
      al_equal(hn, "i64-vec-ref") ||
      al_equal(hn, "f64-vec-ref") ||
      al_equal(hn, "f32-vec-ref") ||
      al_equal(hn, "i32-vec-ref") ||
      al_equal(hn, "u8-vec-ref")) &&
    (n === 2n))) {
    return xarCppRenderIndexCall("al_vec_ref", head(args), head(tail(args)), env, stbl);
  } else if ((al_equal(hn, "i64-vec-from-list") && (n === 1n))) {
    return ("al_i64_vec_from_list(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "f64-vec-from-list") && (n === 1n))) {
    return ("al_f64_vec_from_list(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "f32-vec-from-list") && (n === 1n))) {
    return ("al_f32_vec_from_list(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "i32-vec-from-list") && (n === 1n))) {
    return ("al_i32_vec_from_list(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "u8-vec-from-list") && (n === 1n))) {
    return ("al_u8_vec_from_list(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if (((al_equal(hn, "i64-vec-sum") ||
      al_equal(hn, "f64-vec-sum") ||
      al_equal(hn, "f32-vec-sum") ||
      al_equal(hn, "i32-vec-sum") ||
      al_equal(hn, "u8-vec-sum")) &&
    (n === 1n))) {
    return ("al_vec_sum(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "i32-vec-make") && (n === 2n))) {
    return ("al_i32_vec_make(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "i64-vec-make") && (n === 2n))) {
    return ("al_i64_vec_make(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "f64-vec-make") && (n === 2n))) {
    return ("al_f64_vec_make(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "f32-vec-make") && (n === 2n))) {
    return ("al_f32_vec_make(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "u8-vec-make") && (n === 2n))) {
    return ("al_u8_vec_make(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "vec-make") && (n === 2n))) {
    return ("al_vec_make(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if (((al_equal(hn, "vec-set") ||
      al_equal(hn, "pvec-set") ||
      al_equal(hn, "i32-vec-set") ||
      al_equal(hn, "i64-vec-set") ||
      al_equal(hn, "f64-vec-set") ||
      al_equal(hn, "f32-vec-set") ||
      al_equal(hn, "u8-vec-set")) &&
    (n === 3n))) {
    return ("al_vec_set(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if (((al_equal(hn, "vec-push") || al_equal(hn, "pvec-push")) && (n === 2n))) {
    return ("al_vec_push(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if (((al_equal(hn, "i32-vec-dot") ||
      al_equal(hn, "i64-vec-dot") ||
      al_equal(hn, "f64-vec-dot") ||
      al_equal(hn, "f32-vec-dot")) &&
    (n === 2n))) {
    return ("al_vec_dot(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "u8-vec-find") && (n === 3n))) {
    return ("al_u8_vec_find(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_truthy(xarStrEq2(hn, "map-get", "get")) && (n === 2n))) {
    return ("al_get(" + xarCppRenderExpr(head(args), env, stbl) + ", " + xarCppRenderExpr(head(tail(args)), env, stbl) + ")");
  } else if ((al_truthy(xarStrEq2(hn, "map-get-or", "get-or")) && (n === 3n))) {
    return ("al_map_get_or(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_truthy(xarStrEq2(hn, "vec-get-or", "pvec-get-or")) && (n === 3n))) {
    return ("al_vec_get_or(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "list-head-or") && (n === 2n))) {
    return ("al_list_head_or(" + xarCppRenderExpr(head(args), env, stbl) + ", " + xarCppRenderExpr(head(tail(args)), env, stbl) + ")");
  } else if ((al_truthy(xarStrEq2(hn, "map-has", "has")) && (n === 2n))) {
    return ("al_has(" + xarCppRenderExpr(head(args), env, stbl) + ", " + xarCppRenderExpr(head(tail(args)), env, stbl) + ")");
  } else if ((al_truthy(xarStrEq2(hn, "map-put", "put")) && (n === 3n))) {
    return ("al_put(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_truthy(xarStrEq2(hn, "map-del", "del")) && (n === 2n))) {
    return ("al_del(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "map-keys") && (n === 1n))) {
    return ("al_map_keys(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "map-vals") && (n === 1n))) {
    return ("al_map_vals(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if (((al_equal(hn, "slice") ||
      al_equal(hn, "substring") ||
      al_equal(hn, "sub") ||
      al_equal(hn, "vec-slice")) &&
    (n === 3n))) {
    return ("al_sub(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if (((al_equal(hn, "string-length") ||
      al_equal(hn, "vec-len") ||
      al_equal(hn, "pvec-len") ||
      al_equal(hn, "xa-pvec-len") ||
      al_equal(hn, "map-len") ||
      al_equal(hn, "length") ||
      al_equal(hn, "slice-len") ||
      al_equal(hn, "bytes-len") ||
      al_equal(hn, "i64-vec-len") ||
      al_equal(hn, "f64-vec-len") ||
      al_equal(hn, "f32-vec-len") ||
      al_equal(hn, "i32-vec-len") ||
      al_equal(hn, "u8-vec-len") ||
      al_equal(hn, "len")) &&
    (n === 1n))) {
    return ("al_len(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if (al_truthy(xarStrEq2(hn, "string-append", "cat"))) {
    const vals = xarCppRenderExprList(args, env, stbl, null);
    if ((vals === null)) {
      return "std::string{}";
    } else if ((tail(vals) === null)) {
      return head(vals);
    } else {
      return ("al_cat(" + stringJoin(vals, ", ") + ")");
    }
  } else if (((al_equal(hn, "str") ||
      al_equal(hn, "number-to-string") ||
      al_equal(hn, "symbol-to-string") ||
      al_equal(hn, "f64->str") ||
      al_equal(hn, "f64-to-str")) &&
    (n === 1n))) {
    return ("al_str(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_truthy(xarStrEq2(hn, "string-to-symbol", "sym")) && (n === 1n))) {
    return ("al_sym(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if (((al_equal(hn, "int") ||
      al_equal(hn, "string-to-number") ||
      al_equal(hn, "f64->int") ||
      al_equal(hn, "f64-to-int")) &&
    (n === 1n))) {
    return ("al_int(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if (((al_equal(hn, "f64") || al_equal(hn, "int->f64") || al_equal(hn, "int-to-f64")) && (n === 1n))) {
    return ("al_f64(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "pairp") && (n === 1n))) {
    return ("al_is_pair(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if (((al_equal(hn, "vecp") ||
      al_equal(hn, "pvecp") ||
      al_equal(hn, "i64-vecp") ||
      al_equal(hn, "f64-vecp") ||
      al_equal(hn, "f32-vecp") ||
      al_equal(hn, "i32-vecp") ||
      al_equal(hn, "u8-vecp")) &&
    (n === 1n))) {
    return ("al_is_vec(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "symbolp") && (n === 1n))) {
    return ("al_is_sym(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "stringp") && (n === 1n))) {
    return ("al_is_str(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "numberp") && (n === 1n))) {
    return ("al_is_int(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "f64p") && (n === 1n))) {
    return ("al_is_f64(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "mapp") && (n === 1n))) {
    return ("al_is_map(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "listp") && (n === 1n))) {
    return ("al_is_list(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "futurep") && (n === 1n))) {
    return ("al_is_future(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "pidp") && (n === 1n))) {
    return ("al_is_pid(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "fnp") && (n === 1n))) {
    return ("al_is_fn(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "reverse") && (n === 1n))) {
    return ("al_reverse(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "append") && (n >= 2n))) {
    const vals = xarCppRenderExprList(args, env, stbl, null);
    return xarRenderHelperFold("al_append", tail(vals), head(vals));
  } else if ((al_equal(hn, "sha256") && (n === 1n))) {
    return ("al_sha256(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "hmac-sha256") && (n === 2n))) {
    return ("al_hmac_sha256(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "member") && (n === 2n))) {
    return ("al_member(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "assoc") && (n === 2n))) {
    return ("al_assoc(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "format-sexp") && (n === 1n))) {
    return ("al_format_sexp(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "string-join") && (n === 2n))) {
    return ("al_string_join(" + xarCppRenderExpr(head(args), env, stbl) + ", " + xarCppRenderExpr(head(tail(args)), env, stbl) + ")");
  } else if ((al_equal(hn, "string-downcase") && (n === 1n))) {
    return ("al_string_downcase(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "string-find") && (n === 3n))) {
    return ("al_string_find(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "string-eq-at") && (n === 3n))) {
    return ("al_string_eq_at(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "bytes-concat") && (n === 1n))) {
    return ("al_bytes_concat(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "bytes-byte") && (n === 1n))) {
    return ("al_bytes_byte(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "bytes-find-byte") && (n === 3n))) {
    return ("al_bytes_find_byte(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "bytes-skip-ws") && (n === 2n))) {
    return ("al_bytes_skip_ws(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "bytes-scan-atom") && (n === 2n))) {
    return ("al_bytes_scan_atom(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "bytes-u32-at") && (n === 2n))) {
    return ("al_bytes_u32_at(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "bytes-u32") && (n === 1n))) {
    return ("al_bytes_u32(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "bytes-u64") && (n === 1n))) {
    return ("al_bytes_u64(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "bytes-u16") && (n === 1n))) {
    return ("al_bytes_u16(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "bytes-i64") && (n === 1n))) {
    return ("al_bytes_i64(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "bytes-write-file") && (n === 2n))) {
    return ("al_bytes_write_file(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "bytes-read-file") && (n === 1n))) {
    return ("al_bytes_read_file(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "xa-try") && (n === 1n))) {
    return ("al_try(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "parse-lisp") && (n === 1n))) {
    return ("al_parse_lisp(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if (((al_equal(hn, "try-parse-lisp") || al_equal(hn, "xa-std-parse-lisp-try")) && (n === 1n))) {
    return ("al_try_parse_lisp(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if (((al_equal(hn, "read-file") || al_equal(hn, "mmap-file")) && (n === 1n))) {
    return ("al_read_file(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "xa-jit-call") && (n >= 2n))) {
    return ("al_jit_call(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "write-file") && (n === 2n))) {
    return ("al_write_file(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "write-stdout") && (n === 1n))) {
    return ("al_write_stdout(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "write-stderr") && (n === 1n))) {
    return ("al_write_stderr(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "print-err") && (n === 1n))) {
    return ("al_print_err(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "sys-exec") && (n === 2n))) {
    return ("al_sys_exec(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "sys-time-ns") && (n === 0n))) {
    return "al_sys_time_ns()";
  } else if ((al_equal(hn, "sys-stat") && (n === 1n))) {
    return ("al_sys_stat(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "sys-argv") && (n === 0n))) {
    return "al_sys_argv()";
  } else if ((al_equal(hn, "sys-env") && (n === 1n))) {
    return ("al_sys_env(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "sys-mkdir") && (n === 1n))) {
    return ("al_sys_mkdir(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "sys-unlink") && (n === 1n))) {
    return ("al_sys_unlink(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "sys-rmdir") && (n === 1n))) {
    return ("al_sys_rmdir(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "sys-exit") && (n === 1n))) {
    return ("al_sys_exit(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "sys-getpid") && (n === 0n))) {
    return "al_sys_getpid()";
  } else if ((al_equal(hn, "sys-sleep-ms") && (n === 1n))) {
    return ("al_sys_sleep_ms(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "self") && (n === 0n))) {
    return "al_self()";
  } else if ((al_equal(hn, "make-pid") && (n === 2n))) {
    return ("al_make_pid(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "spawn") && (n >= 1n))) {
    return ("al_spawn(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "send") && (n === 2n))) {
    return ("al_send(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "recv") && (n === 0n))) {
    return "al_recv()";
  } else if ((al_equal(hn, "monitor") && (n === 1n))) {
    return ("al_monitor(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "node-listen") && (n >= 1n))) {
    return ("al_node_listen(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "node-connect") && (n >= 1n))) {
    return ("al_node_connect(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "node-send") && (n >= 2n))) {
    return ("al_node_send(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if (((al_equal(hn, "pmap") || al_equal(hn, "pmap-vec")) && (n === 2n))) {
    return ("al_pmap(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "pfold") && (n === 3n))) {
    return ("al_pfold(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "abs") && (n === 1n))) {
    return ("al_abs(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "min") && (n === 2n))) {
    return ("al_min(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "max") && (n === 2n))) {
    return ("al_max(" + stringJoin(xarCppRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "sqrt") && (n === 1n))) {
    return ("al_sqrt(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "floor") && (n === 1n))) {
    return ("al_floor(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "ceil") && (n === 1n))) {
    return ("al_ceil(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "round") && (n === 1n))) {
    return ("al_round(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "print") && (n === 1n))) {
    return ("al_print(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "cons") && (n === 2n))) {
    return ("al_cons(" + xarCppRenderExpr(head(args), env, stbl) + ", " + xarCppRenderExpr(head(tail(args)), env, stbl) + ")");
  } else if ((al_equal(hn, "car") && (n === 1n))) {
    return ("al_head(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "cdr") && (n === 1n))) {
    return ("al_tail(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "cadr") && (n === 1n))) {
    return ("al_head(al_tail(" + xarCppRenderExpr(head(args), env, stbl) + "))");
  } else if ((al_equal(hn, "cddr") && (n === 1n))) {
    return ("al_tail(al_tail(" + xarCppRenderExpr(head(args), env, stbl) + "))");
  } else if ((al_equal(hn, "caar") && (n === 1n))) {
    return ("al_head(al_head(" + xarCppRenderExpr(head(args), env, stbl) + "))");
  } else if ((al_equal(hn, "cdar") && (n === 1n))) {
    return ("al_tail(al_head(" + xarCppRenderExpr(head(args), env, stbl) + "))");
  } else if ((al_equal(hn, "caddr") && (n === 1n))) {
    return ("al_head(al_tail(al_tail(" + xarCppRenderExpr(head(args), env, stbl) + ")))");
  } else if ((al_equal(hn, "list") && (n === 0n))) {
    return "nullptr";
  } else if (al_equal(hn, "list")) {
    return xarFmtDelim("al_list(", ")", xarCppRenderExprList(args, env, stbl, null), "  ", null, 88n);
  } else if ((al_equal(hn, "vec") || al_equal(hn, "pvec"))) {
    return xarFmtDelim(
      "std::vector<AlVal>{",
      "}",
      xarCppRenderExprList(args, env, stbl, null),
      "  ",
      true,
      88n
    );
  } else if ((al_equal(hn, "make-map") && (n === 0n))) {
    return "AlMap{}";
  } else if (al_equal(hn, "map")) {
    return xarCppRenderMapExpr(args, env, stbl);
  } else if ((al_equal(hn, "funcall") && (n >= 1n))) {
    const f = xarCppWrapRecv(xarCppRenderExpr(head(args), env, stbl));
    const vals0 = xarCppRenderExprList(tail(args), env, stbl, null);
    const restVals = xarCppPackArgs(vals0, xarLamvarCallK(head(args), stbl));
    return (f + "(" + stringJoin(restVals, ", ") + ")");
  } else if ((al_equal(hn, "apply") && (n === 2n))) {
    if ((symbolp(head(args)) &&
      al_equal(al_str(head(args)), "vec") &&
      (xarEnvRmap(env).get("vec") === null))) {
      return ("al_vec_from_list(" + xarCppRenderExpr(head(tail(args)), env, stbl) + ")");
    } else {
      return ("al_apply(" + xarCppRenderExpr(head(args), env, stbl) + ", " + xarCppRenderExpr(head(tail(args)), env, stbl) + ")");
    }
  } else if ((al_equal(hn, "future") && (n >= 1n))) {
    const cap = xarCppCapVal(stbl);
    const stblIn = mapPut(xarCppStblInFn(stbl), "__cpp_cur_ret_ty", null);
    const bstr = xarCppRenderStmts(args, "ret", 1n, env, stblIn, null, null);
    return ("al_future(" + cap + "() -> AlVal {\n" + bstr + "})");
  } else if ((al_equal(hn, "force") && (n === 1n))) {
    return ("al_force(" + xarCppRenderExpr(head(args), env, stbl) + ")");
  } else if (al_equal(hn, "values")) {
    const vals = xarCppRenderExprList(args, env, stbl, null);
    if ((vals === null)) {
      return "nullptr";
    } else if ((tail(vals) === null)) {
      return head(vals);
    } else {
      return ("al_values(" + stringJoin(vals, ", ") + ")");
    }
  } else if (al_equal(hn, "lambda")) {
    if (pairp(args)) {
      return xarCppRenderLambdaExpr(head(args), tail(args), env, stbl);
    } else {
      return xarCppRenderLambdaExpr(null, null, env, stbl);
    }
  } else if (al_equal(hn, "catch-return")) {
    const cap = xarCppCapRef(stbl);
    const stblIn = mapPut(xarCppStblInFn(stbl), "__cpp_cur_ret_ty", null);
    const bstr = xarCppRenderStmts(((args === null) ? [null] : args), "ret", 1n, env, stblIn, null, null);
    return ("al_catch_return(" + cap + "() -> AlVal {\n" + bstr + "})");
  } else if (al_equal(hn, "return-val")) {
    return ("al_return_val(" + ((args === null) ? "nullptr" : xarCppRenderExpr(head(args), env, stbl)) + ")");
  } else if (al_equal(hn, "error")) {
    const vals = xarCppRenderExprList(args, env, stbl, null);
    return ("al_error(" + al_list_head_or(vals, "\"error\"") + ")");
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
    return xarCppRenderIife(expr, env, stbl);
  } else if (al_truthy(xarAdtCtorHeadP(hn, env, stbl))) {
    return xarCppRenderAdtLit(hn, args, env, stbl);
  } else {
    const accHit = ((n === 1n) ? xarCppTryStructAcc(hn, head(args), env, stbl) : null);
    if ((!(accHit === null))) {
      return accHit;
    } else {
      const predHit = ((n === 1n) ? xarCppTryTypePred(hn, head(args), env, stbl) : null);
      if ((!(predHit === null))) {
        return predHit;
      } else {
        return xarCppRenderUserCall(hn, args, env, stbl);
      }
    }
  }
}

/** Render any Alien expression in value position to a C++20 expression string. */
export function xarCppRenderExpr(expr: unknown, env: unknown, stbl: unknown): unknown {
  if ((expr === null)) {
    return "nullptr";
  } else if ((al_eq(expr, true) && (xarEnvRmap(env).get("t") === null))) {
    return "true";
  } else if (numberp(expr)) {
    return xarCppIntLit(expr);
  } else if (f64p(expr)) {
    return xarCppF64Lit(expr);
  } else if (stringp(expr)) {
    return xarCppEscapeStr(expr);
  } else if (symbolp(expr)) {
    const raw = al_str(expr);
    if ((al_truthy(xarCppKeywordSymP(raw)) && (xarEnvRmap(env).get(raw) === null))) {
      return ("al_sym(" + xarCppEscapeStr(raw) + ")");
    } else if (((xarEnvRmap(env).get(raw) === null) && al_truthy(xarAdtZeroFieldInP(expr, env, stbl)))) {
      return xarCppRenderAdtLit(raw, null, env, stbl);
    } else {
      return xarCppEnvLookup(raw, env, stbl);
    }
  } else if (vecp(expr)) {
    return xarFmtDelim(
      "std::vector<AlVal>{",
      "}",
      xarCppRenderExprList(xarVecToList(expr), env, stbl, null),
      "  ",
      true,
      88n
    );
  } else if (pairp(expr)) {
    const hd = head(expr);
    if (symbolp(hd)) {
      return xarCppRenderBuiltinExpr(expr, env, stbl);
    } else {
      const f = xarCppWrapRecv(xarCppRenderExpr(hd, env, stbl));
      const vals = xarCppRenderExprList(tail(expr), env, stbl, null);
      return (f + "(" + stringJoin(vals, ", ") + ")");
    }
  } else {
    return xarCppEscapeStr(formatSexp(expr));
  }
}

/** Compile an `(or p1 p2 ...)` match pattern into a parenthesized C++20 `||` disjunction of sub-pattern predicates. */
export function xarCppPatOr(pats: unknown, scrut: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((pats === null)) {
    if ((acc === null)) {
      return "false";
    } else {
      return ("(" + stringJoin(reverse(acc), " || ") + ")");
    }
  } else {
    return xarCppPatOr(tail(pats), scrut, env, stbl, cons(xarCppPatCond(head(pats), scrut, env, stbl), acc));
  }
}

/** Compile a fixed-length `(list ...)` match pattern into nested C++20 `al_is_pair`/`al_head`/`al_tail` checks. */
export function xarCppPatList(pats: unknown, scrut: unknown, env: unknown, stbl: unknown): unknown {
  if ((pats === null)) {
    return ("al_is_null(" + scrut + ")");
  } else {
    const c0 = xarCppPatCond(head(pats), ("al_head(" + scrut + ")"), env, stbl);
    const c1 = xarCppPatList(tail(pats), ("al_tail(" + scrut + ")"), env, stbl);
    const parts = (
      al_equal(c0, "true")
        ? [("al_is_pair(" + scrut + ")"), c1]
        : [("al_is_pair(" + scrut + ")"), c0, c1]
    );
    return xarFmtBinChain(parts, "&&", "  ", 92n);
  }
}

/** Compile a `(vec ...)` match pattern into a C++20 `al_is_vec` + length check conjoined with element predicates. */
export function xarCppPatVec(pats: unknown, idx: unknown, n: unknown, scrut: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((pats === null)) {
    const hdr = ("al_is_vec(" + scrut + ") && (al_len(" + scrut + ") == " + xarCppIntLit(n) + ")");
    return ("(" + stringJoin(cons(hdr, reverse(acc)), " && ") + ")");
  } else {
    return xarCppPatVec(tail(pats), al_wrap((idx + 1n)), n, scrut, env, stbl, cons(xarCppPatCond(head(pats), ("al_at_c<" + al_str(idx) + ">(" + scrut + ")"), env, stbl), acc));
  }
}

/** Check whether a C++20 scrutinee variable has a known static struct type matching `sname`. */
export function xarCppScrutIsStructP(scrut: unknown, sname: unknown, stbl: unknown): unknown {
  if ((stbl === null)) {
    return null;
  } else {
    const lt = stbl.get(("__cpp_ltype_" + scrut));
    return (
      stringp(lt)
        ? (
          al_equal(lt, sname)
            ? true
            : ((al_len(lt) > al_len(sname)) ? stringEqAt(lt, 0n, (sname + "<")) : null)
        )
        : null
    );
  }
}

/** Check whether a C++20 scrutinee variable has a known static `std::variant` ADT type owning variant `hn`. */
export function xarCppScrutIsVariantP(scrut: unknown, hn: unknown, env: unknown, stbl: unknown): unknown {
  if ((stbl === null)) {
    return null;
  } else {
    const [ak, _bk, _m, _tm] = xarResolveAdtVar(hn, env, stbl);
    const adtTname = ((ak === null) ? null : stbl.get(("__cpp_vowner_" + ak)));
    const lt = stbl.get(("__cpp_ltype_" + scrut));
    return (
      stringp(adtTname)
        ? (
          stringp(lt)
            ? ((!(stbl.has(("__cpp_single_" + ak)))) ? xarCppTypeMatchesP(lt, adtTname) : null)
            : null
        )
        : null
    );
  }
}

/** Check whether an ADT variant belongs to a single-variant same-name ADT emitted as a concrete C++20 struct. */
export function xarCppSingleAdtP(hn: unknown, env: unknown, stbl: unknown): unknown {
  const [ak, _bk, _m, _tm] = xarResolveAdtVar(hn, env, stbl);
  return (
    al_bool((!(ak === null))) &&
    (al_bool((!(stbl === null))) && al_bool(stbl.has(("__cpp_single_" + ak))))
  );
}

/** Resolve the C++20 struct/variant type name for a `match` pattern, propagating generic `<T>` arguments from scrutinee (or leaving bare template name for `al_get_if<V>`). */
export function xarCppPatStructName(hn: unknown, scrut: unknown, env: unknown, stbl: unknown, kw: unknown): unknown {
  const vname0 = xarCppAdtVname(hn, env, stbl, kw);
  const [ak, _bk, _m, _tm] = xarResolveAdtVar(hn, env, stbl);
  const adtTname = (((!(ak === null)) && (!(stbl === null))) ? stbl.get(("__cpp_vgeneric_" + ak)) : null);
  const lt = ((stbl === null) ? null : stbl.get(("__cpp_ltype_" + scrut)));
  const targs = (((!(adtTname === null)) && stringp(lt)) ? xarCppExtractTargsAny(lt, adtTname) : "");
  return (vname0 + targs);
}

/** Format a C++20 field access over a pointer `v->field` or value `v.field`. */
export function xarCppFieldAccess(base: unknown, isPtr: unknown, rawField: unknown, kw: unknown): unknown {
  return (base + (al_truthy(isPtr) ? "->" : ".") + xarCppSanitizeIdent(rawField, kw));
}

/** Test whether field `raw-field` on struct/variant `hn` was boxed in `AlBox<T>` during prescan. */
export function xarCppPatFieldBoxedP(hn: unknown, rawField: unknown, env: unknown, stbl: unknown): unknown {
  if (((stbl === null) || (hn === null))) {
    return null;
  } else {
    const bx = stbl.get("__cpp_acc_boxed");
    if ((bx === null)) {
      return null;
    } else {
      const flow = stringDowncase(rawField);
      const cm = xarEnvCurmod(env);
      const [tmod, mem] = xarResolveModSym(hn, true, env, stbl);
      const base = (
        (!(tmod === null))
          ? (tmod + "/" + stringDowncase(mem) + "-" + flow)
          : (stringDowncase(hn) + "-" + flow)
      );
      const cmKey = (((!(tmod === null)) || (cm === null)) ? null : (cm + "/" + base));
      return (al_bool(bx.has(base)) || (al_bool((!(cmKey === null))) && al_bool(bx.has(cmKey))));
    }
  }
}

/** Compile struct/ADT pattern sub-patterns into C++20 field predicates over a bound pointer or direct struct. */
export function xarCppPatStructFieldsDirect(fields: unknown, args: unknown, base: unknown, isPtr: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if (((fields === null) || (args === null))) {
    return reverse(acc);
  } else {
    const facc = xarCppFieldAccess(base, isPtr, al_str(head(fields)), xarCppStblKw(stbl));
    const sub = xarCppPatCond(head(args), facc, env, stbl);
    return xarCppPatStructFieldsDirect(tail(fields), tail(args), base, isPtr, env, stbl, (al_equal(sub, "true") ? acc : cons(sub, acc)));
  }
}

/** Compile a nested struct/ADT variant pattern into a C++20 `al_get_if<T>` predicate conjoined with field predicates. */
export function xarCppPatStruct(hn: unknown, fields: unknown, args: unknown, scrut: unknown, env: unknown, stbl: unknown): unknown {
  const kw = xarCppStblKw(stbl);
  const sname = xarCppPatStructName(hn, scrut, env, stbl, kw);
  const isSingle = xarCppSingleAdtP(hn, env, stbl);
  const direct = (al_truthy(isSingle) ? xarCppScrutIsStructP(scrut, sname, stbl) : null);
  const useStd = xarCppScrutIsVariantP(scrut, hn, env, stbl);
  const getExpr = (
    al_truthy(useStd)
      ? ("std::get_if<" + sname + ">(&" + scrut + ")")
      : ("al_get_if<" + sname + ">(" + scrut + ")")
  );
  const hdr = (al_truthy(direct) ? "true" : ("(" + getExpr + " != nullptr)"));
  const base = (al_truthy(direct) ? scrut : ("(*" + getExpr + ")"));
  const subs = xarCppPatStructFieldsDirect(fields, args, base, null, env, stbl, null);
  if ((subs === null)) {
    return hdr;
  } else if (al_truthy(direct)) {
    if ((tail(subs) === null)) {
      return head(subs);
    } else {
      return ("(" + stringJoin(subs, " && ") + ")");
    }
  } else {
    return ("(" + stringJoin(cons(hdr, subs), " && ") + ")");
  }
}

/** Compile a quoted literal pattern into a C++20 equality test. */
export function xarCppPatQuoteEq(q: unknown, scrut: unknown): unknown {
  if ((q === null)) {
    return ("al_is_null(" + scrut + ")");
  } else if (al_eq(q, true)) {
    return ("al_eq(" + scrut + ", true)");
  } else if ((numberp(q) || al_truthy(xarFiniteF64P(q)) || stringp(q) || symbolp(q))) {
    return ("al_eq(" + scrut + ", " + xarCppRenderQuote(q) + ")");
  } else {
    return ("al_equal(" + scrut + ", " + xarCppRenderQuote(q) + ")");
  }
}

/** Compile a single Alien `match` pattern into a C++20 boolean predicate expression over `scrut`, using `al_eq` for literal arms. */
export function xarCppPatCond(pat: unknown, scrut: unknown, env: unknown, stbl: unknown): unknown {
  const nullFn = (
    ((!(stbl === null)) && al_truthy(stbl.get(("__cpp_is_list_" + scrut))))
      ? "al_list_empty("
      : "al_is_null("
  );
  if ((pat === null)) {
    return (nullFn + scrut + ")");
  } else if (al_eq(pat, true)) {
    return ("al_eq(" + scrut + ", true)");
  } else if (numberp(pat)) {
    return ("al_eq(" + scrut + ", " + xarCppIntLit(pat) + ")");
  } else if (f64p(pat)) {
    if (al_truthy(xarFiniteF64P(pat))) {
      return ("al_eq(" + scrut + ", " + xarCppF64Lit(pat) + ")");
    } else {
      return ("al_equal(" + scrut + ", " + xarCppF64Lit(pat) + ")");
    }
  } else if (stringp(pat)) {
    return ("al_equal(" + scrut + ", " + xarCppEscapeStr(pat) + ")");
  } else if (symbolp(pat)) {
    const nm = al_str(pat);
    if (al_equal(nm, "nil")) {
      return (nullFn + scrut + ")");
    } else if (al_equal(nm, "t")) {
      return ("al_eq(" + scrut + ", true)");
    } else if (al_truthy(xarCppKeywordSymP(nm))) {
      return ("al_eq(" + scrut + ", al_sym(" + xarCppEscapeStr(nm) + "))");
    } else if (al_truthy(xarAdtZeroFieldInP(pat, env, stbl))) {
      return xarCppPatStruct(nm, null, null, scrut, env, stbl);
    } else {
      return "true";
    }
  } else if ((!pairp(pat))) {
    return "true";
  } else if ((symbolp(head(pat)) && al_eq(head(pat), sym("quote")))) {
    if ((head(tail(pat)) === null)) {
      return (nullFn + scrut + ")");
    } else {
      return xarCppPatQuoteEq(head(tail(pat)), scrut);
    }
  } else if ((symbolp(head(pat)) && al_eq(head(pat), sym("__xa_vec_lit")))) {
    return ("al_equal(" + scrut + ", " + xarCppRenderQuote(pat) + ")");
  } else if (symbolp(head(pat))) {
    const hn = al_str(head(pat));
    const args = tail(pat);
    if (al_equal(hn, "or")) {
      return xarCppPatOr(args, scrut, env, stbl, null);
    } else if (al_equal(hn, "cons")) {
      if ((xarProperListLen(args) === 2n)) {
        return ("(al_is_pair(" + scrut + ") && " + xarCppPatCond(head(args), ("al_head(" + scrut + ")"), env, stbl) + " && " + xarCppPatCond(head(tail(args)), ("al_tail(" + scrut + ")"), env, stbl) + ")");
      } else {
        return "false";
      }
    } else if (al_equal(hn, "list")) {
      return xarCppPatList(args, scrut, env, stbl);
    } else if (al_equal(hn, "vec")) {
      return xarCppPatVec(args, 0n, xarProperListLen(args), scrut, env, stbl, null);
    } else if (al_truthy(xarStblHasInP(hn, env, stbl))) {
      return xarCppPatStruct(hn, xarStblGetFieldsIn(hn, env, stbl), args, scrut, env, stbl);
    } else {
      return "false";
    }
  } else {
    return "false";
  }
}

/** Collect pattern variable bindings from a `(list ...)` pattern by walking nested `al_head`/`al_tail` accessors. */
export function xarCppPatCollectListBinds(pats: unknown, access: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((pats === null)) {
    return acc;
  } else {
    return xarCppPatCollectListBinds(tail(pats), ("al_tail(" + access + ")"), env, stbl, xarCppPatCollectBinds(head(pats), ("al_head(" + access + ")"), env, stbl, acc));
  }
}

/** Collect pattern variable bindings from a `(vec ...)` pattern using indexed `al_at_c<idx>(scrut)` accessors. */
export function xarCppPatCollectVecBinds(pats: unknown, idx: unknown, access: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((pats === null)) {
    return acc;
  } else {
    return xarCppPatCollectVecBinds(tail(pats), al_wrap((idx + 1n)), access, env, stbl, xarCppPatCollectBinds(head(pats), ("al_at_c<" + al_str(idx) + ">(" + access + ")"), env, stbl, acc));
  }
}

/** Collect pattern variable bindings from struct/ADT fields over a bound pointer (`v->f`) or value (`v.f`), marking boxed fields. */
export function xarCppPatCollectStructBindsDirect(hn: unknown, fields: unknown, args: unknown, base: unknown, isPtr: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if (((fields === null) || (args === null))) {
    return acc;
  } else {
    const fraw = al_str(head(fields));
    const facc = xarCppFieldAccess(base, isPtr, fraw, xarCppStblKw(stbl));
    const p = head(args);
    const acc2 = (
      (symbolp(p) &&
        (!(al_equal(al_str(p), "_"))) &&
        (!(al_equal(al_str(p), "nil"))) &&
        (!(al_equal(al_str(p), "t"))) &&
        (!al_truthy(xarCppKeywordSymP(al_str(p)))) &&
        (!(al_truthy(xarAdtZeroFieldInP(p, env, stbl)))))
        ? cons([p, facc, xarCppPatFieldBoxedP(hn, fraw, env, stbl)], acc)
        : xarCppPatCollectBinds(p, facc, env, stbl, acc)
    );
    return xarCppPatCollectStructBindsDirect(hn, tail(fields), tail(args), base, isPtr, env, stbl, acc2);
  }
}

/** Walk a `match` pattern and accumulate `#(var access-expr is-boxed)` triples for every non-wildcard pattern variable. */
export function xarCppPatCollectBinds(pat: unknown, access: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat))) {
    return acc;
  } else if (symbolp(pat)) {
    const nm = al_str(pat);
    if ((al_equal(nm, "_") ||
      al_equal(nm, "nil") ||
      al_equal(nm, "t") ||
      al_truthy(xarCppKeywordSymP(nm)) ||
      al_truthy(xarAdtZeroFieldInP(pat, env, stbl)))) {
      return acc;
    } else {
      return cons([pat, access, null], acc);
    }
  } else if ((!pairp(pat))) {
    return acc;
  } else if ((symbolp(head(pat)) &&
    (al_eq(head(pat), sym("quote")) ||
      al_eq(head(pat), sym("__xa_vec_lit")) ||
      al_eq(head(pat), sym("or"))))) {
    return acc;
  } else if (symbolp(head(pat))) {
    const hn = al_str(head(pat));
    const args = tail(pat);
    if ((al_equal(hn, "cons") && (xarProperListLen(args) === 2n))) {
      return xarCppPatCollectBinds(head(tail(args)), ("al_tail(" + access + ")"), env, stbl, xarCppPatCollectBinds(head(args), ("al_head(" + access + ")"), env, stbl, acc));
    } else if (al_equal(hn, "list")) {
      return xarCppPatCollectListBinds(args, access, env, stbl, acc);
    } else if (al_equal(hn, "vec")) {
      return xarCppPatCollectVecBinds(args, 0n, access, env, stbl, acc);
    } else if (al_truthy(xarStblHasInP(hn, env, stbl))) {
      const sname = xarCppPatStructName(hn, access, env, stbl, xarCppStblKw(stbl));
      const isSingle = xarCppSingleAdtP(hn, env, stbl);
      const direct = (al_truthy(isSingle) ? xarCppScrutIsStructP(access, sname, stbl) : null);
      const useStd = xarCppScrutIsVariantP(access, hn, env, stbl);
      const base = (al_truthy(direct) ? access : (al_truthy(useStd) ? ("(*std::get_if<" + sname + ">(&" + access + "))") : ("(*al_get_if<" + sname + ">(" + access + "))")));
      return xarCppPatCollectStructBindsDirect(hn, xarStblGetFieldsIn(hn, env, stbl), args, base, null, env, stbl, acc);
    } else {
      return acc;
    }
  } else {
    return acc;
  }
}

/** Test whether raw symbol name starts with `_` (intentional unused binder convention) so C++20 emits `[[maybe_unused]]`. */
export function xarCppUnderPrefixedP(sym_2: unknown): unknown {
  return (
    symbolp(sym_2)
      ? (() => {
        const s = al_str(sym_2);
        return (al_bool((al_len(s) > 1n)) && al_bool((al_at(s, 0n) === 95n)));
      })()
      : null
  );
}

/** Emit pattern variable bindings for a C++20 `match` arm, unwrapping `AlBox<std::variant<...>>` via `al_unbox` and respecting `setq` mutability and `[[maybe_unused]]`. */
export function xarCppEmitPatBinds(bnds: unknown, lvl: unknown, env: unknown, stbl: unknown, bodyRefs: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return [env, stbl, bytesConcat(reverse(acc))];
  } else {
    const b = head(bnds);
    const sym_2 = al_at(b, 0n);
    const rhs0 = al_at(b, 1n);
    const isBox = al_at(b, 2n);
    const rhs = (al_truthy(isBox) ? ("al_unbox(" + rhs0 + ")") : rhs0);
    const pad = xarCppIndent(lvl);
    const isMut = xarCppSymMutInP(sym_2, stbl);
    const isUnused = al_or(
      xarCppUnderPrefixedP(sym_2),
      () => (al_bool((!(bodyRefs === null))) && (symbolp(sym_2) && al_bool((!bodyRefs.has(al_str(sym_2))))))
    );
    const muPfx = (al_truthy(isUnused) ? "[[maybe_unused]] " : "");
    const cPfx = (al_truthy(isMut) ? "" : "const ");
    const [nm, env2] = xarCppEnvAlloc(sym_2, env);
    const stbl2 = (
      (al_truthy(isBox) && (!(stbl === null)))
        ? mapPut(stbl, ("__cpp_ltype_" + nm), "AlBox<>")
        : stbl
    );
    return xarCppEmitPatBinds(tail(bnds), lvl, env2, stbl2, bodyRefs, cons((pad + muPfx + cPfx + "auto " + nm + " = " + rhs + ";\n"), acc));
  }
}

/** Inspect whether a top-level `match` pattern is a direct struct or ADT variant pattern for `std::get_if`/`al_get_if`. */
export function xarCppMatchStructPatInfo(pat: unknown, scrut: unknown, env: unknown, stbl: unknown): unknown {
  const kw = xarCppStblKw(stbl);
  if ((symbolp(pat) && al_truthy(xarAdtZeroFieldInP(pat, env, stbl)))) {
    const hn = al_str(pat);
    const sname = xarCppPatStructName(hn, scrut, env, stbl, kw);
    const isSingle = xarCppSingleAdtP(hn, env, stbl);
    const direct = (al_truthy(isSingle) ? xarCppScrutIsStructP(scrut, sname, stbl) : null);
    const useStd = xarCppScrutIsVariantP(scrut, hn, env, stbl);
    return [true, hn, sname, null, null, direct, useStd];
  } else if ((pairp(pat) && symbolp(head(pat)) && al_truthy(xarStblHasInP(al_str(head(pat)), env, stbl)))) {
    const hn = al_str(head(pat));
    const sname = xarCppPatStructName(hn, scrut, env, stbl, kw);
    const fields = xarStblGetFieldsIn(hn, env, stbl);
    const isSingle = xarCppSingleAdtP(hn, env, stbl);
    const direct = (al_truthy(isSingle) ? xarCppScrutIsStructP(scrut, sname, stbl) : null);
    const useStd = xarCppScrutIsVariantP(scrut, hn, env, stbl);
    return [true, hn, sname, fields, tail(pat), direct, useStd];
  } else {
    return [null, null, null, null, null, null, null];
  }
}

/** Non-truncating whitespace flattener for inline C++20 guard lambdas that preserves spaces inside string literals. */
export function xarCppFlattenWsLoop(s: unknown, i: unknown, n: unknown, seg: unknown, inStr: unknown, esc: unknown, inWs: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    const acc2 = (((!al_truthy(inWs)) && (i > seg)) ? cons(al_sub(s, seg, i), acc) : acc);
    const acc3 = ((pairp(acc2) && al_equal(head(acc2), " ")) ? tail(acc2) : acc2);
    return bytesConcat(reverse(acc3));
  } else {
    const cc = al_at(s, i);
    if (al_truthy(inStr)) {
      if (al_truthy(esc)) {
        return xarCppFlattenWsLoop(s, al_wrap((i + 1n)), n, seg, true, null, null, acc);
      } else if ((cc === 92n)) {
        return xarCppFlattenWsLoop(s, al_wrap((i + 1n)), n, seg, true, true, null, acc);
      } else if ((cc === 34n)) {
        return xarCppFlattenWsLoop(s, al_wrap((i + 1n)), n, seg, null, null, null, acc);
      } else {
        return xarCppFlattenWsLoop(s, al_wrap((i + 1n)), n, seg, true, null, null, acc);
      }
    } else if ((cc === 34n)) {
      return xarCppFlattenWsLoop(s, al_wrap((i + 1n)), n, seg, true, null, null, acc);
    } else if (((cc === 10n) || (cc === 13n))) {
      const acc2 = (((!al_truthy(inWs)) && (i > seg)) ? cons(al_sub(s, seg, i), acc) : acc);
      const acc3 = ((al_truthy(inWs) || (acc2 === null)) ? acc2 : cons(" ", acc2));
      return xarCppFlattenWsLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), null, null, true, acc3);
    } else if ((al_truthy(inWs) && ((cc === 32n) || (cc === 9n)))) {
      return xarCppFlattenWsLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), null, null, true, acc);
    } else {
      return xarCppFlattenWsLoop(s, al_wrap((i + 1n)), n, (al_truthy(inWs) ? i : seg), null, null, null, acc);
    }
  }
}

/** Flatten multi-line C++20 statements onto a single line without any length truncation. */
export function xarCppFlattenWs(s: unknown): unknown {
  return xarCppFlattenWsLoop(s, 0n, al_len(s), 0n, null, null, true, null);
}

/** Render a `:when` guard expression with pattern bindings available inside a non-truncating C++20 IIFE predicate. */
export function xarCppRenderGuardWithBinds(guard: unknown, bnds: unknown, env: unknown, stbl: unknown): unknown {
  if ((bnds === null)) {
    return xarCppRenderCond(guard, env, stbl);
  } else {
    const grefs = xarCppCollectFormRefs(guard, new Map());
    const cap = xarCppCapRef(stbl);
    const stblIn = xarCppStblInFn(stbl);
    const [env2, stbl2, bndS] = xarCppEmitPatBinds(bnds, 0n, env, stblIn, grefs, null);
    const gstr = xarCppRenderCond(guard, env2, stbl2);
    return (cap + "() -> bool { " + xarCppFlattenWs(bndS) + " return " + gstr + "; }()");
  }
}

/** Emit a C++20 fallback statement when a `match`, `cond`, or `if` block ends without matching in return mode. */
export function xarCppEmitNilFallback(mode: unknown, lvl: unknown, env: unknown, stbl: unknown, _multiRet: unknown): unknown {
  const pad = xarCppIndent(lvl);
  const rty0 = ((stbl === null) ? null : stbl.get("__cpp_cur_ret_ty"));
  const rty = xarCppResolveAlias(rty0, env, stbl);
  if (al_equal(mode, "void")) {
    return "";
  } else if ((stringp(rty) && al_truthy(stringEqAt(rty, 0n, "std::optional<")))) {
    return (pad + "return std::nullopt;\n");
  } else if ((stringp(rty) && al_equal(rty, "bool"))) {
    return (pad + "return false;\n");
  } else if (al_equal(mode, "ret-typed")) {
    return (pad + "return {};\n");
  } else {
    return (pad + "return nullptr;\n");
  }
}

/** Emit C++20 `if` arms for expanded alternatives of a guarded `(or ...)` pattern. */
export function xarCppRenderMatchOrGuarded(scrut: unknown, alts: unknown, guard: unknown, body: unknown, rem: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, first: unknown, isAdt: unknown, multiRet: unknown, doneVar: unknown, prevConds: unknown, acc: unknown): unknown {
  if ((alts === null)) {
    const acc2 = (al_truthy(first) ? acc : cons((xarCppIndent(lvl) + "}\n"), acc));
    return xarCppRenderMatchClausesLoop(scrut, rem, mode, lvl, env, stbl, isAdt, multiRet, doneVar, acc2);
  } else {
    const pat = head(alts);
    const isWild = (al_eq(pat, sym("_")) ? true : (al_truthy(isAdt) ? al_eq(pat, true) : null));
    const condBase = (al_truthy(isWild) ? "true" : xarCppPatCond(pat, scrut, env, stbl));
    const baseTrue = al_equal(condBase, "true");
    const pad = xarCppIndent(lvl);
    const bnds = (al_truthy(isWild) ? null : reverse(xarCppPatCollectBinds(pat, scrut, env, stbl, null)));
    const brefs = xarCppCollectFormRefs(body, new Map());
    const [env2, stbl2, bndS] = xarCppEmitPatBinds(bnds, al_wrap((lvl + 1n)), env, stbl, brefs, null);
    const gstr = xarCppRenderGuardWithBinds(guard, bnds, env, stbl);
    const c1 = (al_truthy(baseTrue) ? gstr : (condBase + " && " + gstr));
    const c2 = xarPrependPrevNegs(prevConds, c1, "go");
    const c3 = ((doneVar === null) ? c2 : ("!" + doneVar + " && (" + c2 + ")"));
    const condS = xarIndentCont(c3, pad);
    const mark = ((doneVar === null) ? "" : (xarCppIndent(al_wrap((lvl + 1n))) + doneVar + " = true;\n"));
    const bstr = xarCppRenderStmts(body, mode, al_wrap((lvl + 1n)), env2, stbl2, multiRet, null);
    const hdr = (pad + (al_truthy(first) ? "if (" : "} else if (") + condS + ") {\n");
    return xarCppRenderMatchOrGuarded(scrut, tail(alts), guard, body, rem, mode, lvl, env, stbl, null, isAdt, multiRet, doneVar, cons(condBase, prevConds), cons(bstr, cons(mark, cons(bndS, cons(hdr, acc)))));
  }
}

/** Check whether any clause in a `match` clause list carries a `:when` guard (used to add `done` flag in void mode). */
export function xarCppMatchHasGuardP(clauses: unknown): unknown {
  if ((clauses === null)) {
    return null;
  } else if ((!pairp(head(clauses)))) {
    return xarCppMatchHasGuardP(tail(clauses));
  } else {
    const [_p, hasG, _g, _b] = xarSplitMatchClause(head(clauses));
    if (al_truthy(hasG)) {
      return true;
    } else {
      return xarCppMatchHasGuardP(tail(clauses));
    }
  }
}

/** Emit sequential C++20 `if` blocks for `match` clauses using `std::get_if<...>(&scrut)` / `al_get_if<...>(scrut)`. */
export function xarCppRenderMatchClausesLoop(scrut: unknown, clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, isAdt: unknown, multiRet: unknown, doneVar: unknown, acc: unknown): unknown {
  if ((clauses === null)) {
    return bytesConcat(reverse(cons(xarCppEmitNilFallback(mode, lvl, env, stbl, multiRet), acc)));
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarCppRenderMatchClausesLoop(scrut, rem, mode, lvl, env, stbl, isAdt, multiRet, doneVar, acc);
    } else {
      const [pat, hasG, guard, rawBody] = xarSplitMatchClause(cl);
      const body = ((rawBody === null) ? [null] : rawBody);
      if (al_truthy(xarPatHasOrBindsInP(pat, env, stbl))) {
        const alts = xarPatExpandOrsIn(pat, env, stbl);
        if (al_truthy(hasG)) {
          return xarCppRenderMatchOrGuarded(scrut, alts, guard, body, rem, mode, lvl, env, stbl, true, isAdt, multiRet, doneVar, null, acc);
        } else {
          return xarCppRenderMatchClausesLoop(scrut, xarOrPlainClauses(alts, body, rem), mode, lvl, env, stbl, isAdt, multiRet, doneVar, acc);
        }
      } else {
        const isWild = (al_eq(pat, sym("_")) ? true : (al_truthy(isAdt) ? al_eq(pat, true) : null));
        const pad = xarCppIndent(lvl);
        const pad1 = xarCppIndent(al_wrap((lvl + 1n)));
        const pad2 = xarCppIndent(al_wrap((lvl + 2n)));
        const mark1 = ((doneVar === null) ? "" : (pad1 + doneVar + " = true;\n"));
        const mark2 = ((doneVar === null) ? "" : (pad2 + doneVar + " = true;\n"));
        const donePfx = ((doneVar === null) ? "" : ("!" + doneVar + " && "));
        const brefs = (al_truthy(isWild) ? new Map() : (al_truthy(hasG) ? xarCppCollectFormRefs(guard, xarCppCollectFormRefs(body, new Map())) : xarCppCollectFormRefs(body, new Map())));
        const [isSp, spHn, sname, fields, pargs, direct, useStd] = (
  al_truthy(isWild)
    ? [null, null, null, null, null, null, null]
    : xarCppMatchStructPatInfo(pat, scrut, env, stbl)
);
        if (al_truthy(isSp)) {
          if (al_truthy(direct)) {
            const subConds = xarCppPatStructFieldsDirect(fields, pargs, scrut, null, env, stbl, null);
            const bnds = reverse(xarCppPatCollectStructBindsDirect(spHn, fields, pargs, scrut, null, env, stbl, null));
            if (((subConds === null) && (!al_truthy(hasG)) && (doneVar === null))) {
              const [env2, stbl2, bs0] = xarCppEmitPatBinds(bnds, lvl, env, stbl, brefs, null);
              const b0 = xarCppRenderStmts(body, mode, lvl, env2, stbl2, multiRet, null);
              return bytesConcat(reverse(cons(b0, cons(bs0, acc))));
            } else {
              const subC = ((subConds === null) ? "true" : stringJoin(subConds, " && "));
              const fullC = ((doneVar === null) ? subC : (al_equal(subC, "true") ? ("!" + doneVar) : ("!" + doneVar + " && (" + subC + ")")));
              const [env2, stbl2, bndS] = xarCppEmitPatBinds(bnds, al_wrap((lvl + 1n)), env, stbl, brefs, null);
              const inner = (
                al_truthy(hasG)
                  ? (() => {
                    const gstr = xarIndentCont(xarCppStripOuterParens(xarCppRenderCond(guard, env2, stbl2)), pad1);
                    const bstr = xarCppRenderStmts(body, mode, al_wrap((lvl + 2n)), env2, stbl2, multiRet, null);
                    return (bndS + pad1 + "if (" + gstr + ") {\n" + mark2 + bstr + pad1 + "}\n");
                  })()
                  : (bndS + mark1 + xarCppRenderStmts(body, mode, al_wrap((lvl + 1n)), env2, stbl2, multiRet, null))
              );
              const blk = (pad + "if (" + xarIndentCont(fullC, pad) + ") {\n" + inner + pad + "}\n");
              return xarCppRenderMatchClausesLoop(scrut, rem, mode, lvl, env, stbl, isAdt, multiRet, doneVar, cons(blk, acc));
            }
          } else {
            const [sv, envS] = xarCppEnvAlloc(sym("xar_v"), env);
            const getCall = (
              al_truthy(useStd)
                ? ("std::get_if<" + sname + ">(&" + scrut + ")")
                : ("al_get_if<" + sname + ">(" + scrut + ")")
            );
            const subConds = xarCppPatStructFieldsDirect(fields, pargs, sv, true, env, stbl, null);
            const bnds = reverse(xarCppPatCollectStructBindsDirect(spHn, fields, pargs, sv, true, env, stbl, null));
            const needVoid = (al_bool((subConds === null)) && al_bool((bnds === null)));
            const condTail = (((doneVar === null) && (subConds === null)) ? "" : ((subConds === null) ? ("; !" + doneVar + " && " + sv + " != nullptr") : ("; " + donePfx + sv + " != nullptr && " + ((tail(subConds) === null) ? head(subConds) : ("(" + stringJoin(subConds, " && ") + ")")))));
            const hdr = (pad + "if (const auto* " + sv + " = " + getCall + condTail + ") {\n");
            const [env2, stbl2, bndS] = xarCppEmitPatBinds(bnds, al_wrap((lvl + 1n)), envS, stbl, brefs, null);
            const vvoid = (al_truthy(needVoid) ? (pad1 + "(void)" + sv + ";\n") : "");
            const inner = (
              al_truthy(hasG)
                ? (() => {
                  const gstr = xarIndentCont(xarCppStripOuterParens(xarCppRenderCond(guard, env2, stbl2)), pad1);
                  const bstr = xarCppRenderStmts(body, mode, al_wrap((lvl + 2n)), env2, stbl2, multiRet, null);
                  return (vvoid + bndS + pad1 + "if (" + gstr + ") {\n" + mark2 + bstr + pad1 + "}\n");
                })()
                : (vvoid + bndS + mark1 + xarCppRenderStmts(body, mode, al_wrap((lvl + 1n)), env2, stbl2, multiRet, null))
            );
            const blk = (hdr + inner + pad + "}\n");
            return xarCppRenderMatchClausesLoop(scrut, rem, mode, lvl, env, stbl, isAdt, multiRet, doneVar, cons(blk, acc));
          }
        } else {
          const condBase = (al_truthy(isWild) ? "true" : xarCppPatCond(pat, scrut, env, stbl));
          const baseTrue = al_equal(condBase, "true");
          const bnds = (al_truthy(isWild) ? null : reverse(xarCppPatCollectBinds(pat, scrut, env, stbl, null)));
          if ((al_truthy(baseTrue) && (!al_truthy(hasG)) && (doneVar === null))) {
            const [env2, stbl2, bs0] = xarCppEmitPatBinds(bnds, lvl, env, stbl, brefs, null);
            const b0 = xarCppRenderStmts(body, mode, lvl, env2, stbl2, multiRet, null);
            return bytesConcat(reverse(cons(b0, cons(bs0, acc))));
          } else if ((al_truthy(baseTrue) && (!al_truthy(hasG)))) {
            const [env2, stbl2, bndS] = xarCppEmitPatBinds(bnds, al_wrap((lvl + 1n)), env, stbl, brefs, null);
            const bstr = xarCppRenderStmts(body, mode, al_wrap((lvl + 1n)), env2, stbl2, multiRet, null);
            const blk = (pad + "if (!" + doneVar + ") {\n" + bndS + mark1 + bstr + pad + "}\n");
            return bytesConcat(reverse(cons(blk, acc)));
          } else if (al_truthy(baseTrue)) {
            const [env2, stbl2, bndS] = xarCppEmitPatBinds(bnds, al_wrap((lvl + 1n)), env, stbl, brefs, null);
            const gstr = xarIndentCont(xarCppStripOuterParens(xarCppRenderCond(guard, env2, stbl2)), pad1);
            const bstr = xarCppRenderStmts(body, mode, al_wrap((lvl + 2n)), env2, stbl2, multiRet, null);
            const blk = (
              (doneVar === null)
                ? (pad + "{\n" + bndS + pad1 + "if (" + gstr + ") {\n" + bstr + pad1 + "}\n" + pad + "}\n")
                : (pad + "if (!" + doneVar + ") {\n" + bndS + pad1 + "if (" + gstr + ") {\n" + mark2 + bstr + pad1 + "}\n" + pad + "}\n")
            );
            return xarCppRenderMatchClausesLoop(scrut, rem, mode, lvl, env, stbl, isAdt, multiRet, doneVar, cons(blk, acc));
          } else {
            const fullC = ((doneVar === null) ? condBase : ("!" + doneVar + " && (" + condBase + ")"));
            const [env2, stbl2, bndS] = xarCppEmitPatBinds(bnds, al_wrap((lvl + 1n)), env, stbl, brefs, null);
            const inner = (
              al_truthy(hasG)
                ? (() => {
                  const gstr = xarIndentCont(xarCppStripOuterParens(xarCppRenderCond(guard, env2, stbl2)), pad1);
                  const bstr = xarCppRenderStmts(body, mode, al_wrap((lvl + 2n)), env2, stbl2, multiRet, null);
                  return (bndS + pad1 + "if (" + gstr + ") {\n" + mark2 + bstr + pad1 + "}\n");
                })()
                : (bndS + mark1 + xarCppRenderStmts(body, mode, al_wrap((lvl + 1n)), env2, stbl2, multiRet, null))
            );
            const blk = (pad + "if (" + xarIndentCont(xarCppStripOuterParens(fullC), pad) + ") {\n" + inner + pad + "}\n");
            return xarCppRenderMatchClausesLoop(scrut, rem, mode, lvl, env, stbl, isAdt, multiRet, doneVar, cons(blk, acc));
          }
        }
      }
    }
  }
}

/** Emit all clauses for a C++20 `match` statement, introducing a `done` flag when in void mode. */
export function xarCppRenderMatchClauses(scrut: unknown, clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, isAdt: unknown, multiRet: unknown): unknown {
  if ((al_equal(mode, "void") && (pairp(tail(clauses)) || al_truthy(xarCppMatchHasGuardP(clauses))))) {
    const [dv, env2] = xarCppEnvAlloc(sym("xar_mdone"), env);
    return (xarCppIndent(lvl) + "bool " + dv + " = false;\n" + xarCppRenderMatchClausesLoop(scrut, clauses, mode, lvl, env2, stbl, isAdt, multiRet, dv, null));
  } else {
    return xarCppRenderMatchClausesLoop(scrut, clauses, mode, lvl, env, stbl, isAdt, multiRet, null, null);
  }
}

/** Pre-scan an AST body once to collect every `(setq sym ...)` target symbol string into a HAMT map for O(1) mutability checks. */
export function xarCppCollectMuts(forms: unknown, acc: unknown): unknown {
  if ((!pairp(forms))) {
    return acc;
  } else {
    const a = head(forms);
    if (symbolp(a)) {
      if ((al_eq(a, sym("quote")) || al_eq(a, sym("quasiquote")))) {
        return acc;
      } else if ((al_eq(a, sym("setq")) && pairp(tail(forms)) && symbolp(head(tail(forms))))) {
        const s = al_str(head(tail(forms)));
        const acc1 = (acc.has(s) ? acc : mapPut(acc, s, true));
        return xarCppCollectMuts(tail(tail(forms)), acc1);
      } else {
        return xarCppCollectMuts(tail(forms), acc);
      }
    } else if (pairp(a)) {
      return xarCppCollectMuts(tail(forms), xarCppCollectMuts(a, acc));
    } else {
      return xarCppCollectMuts(tail(forms), acc);
    }
  }
}

/** O(1) mutability lookup against the function body's pre-scanned `setq` target map stored in `stbl`. */
export function xarCppSymMutInP(sym_2: unknown, stbl: unknown): unknown {
  return (
    symbolp(sym_2)
      ? (
        (!(stbl === null))
          ? (() => {
            const m = stbl.get("__cpp_muts");
            return (al_bool((!(m === null))) && al_bool(m.has(al_str(sym_2))));
          })()
          : null
      )
      : null
  );
}

/** Emit a rendered C++20 expression as a `return expr;` statement or a void statement. */
export function xarCppEmitRetStr(s: unknown, mode: unknown, lvl: unknown, _multiRet: unknown): unknown {
  const pad = xarCppIndent(lvl);
  const s2 = xarIndentCont(s, pad);
  if (al_equal(mode, "void")) {
    return (pad + "(void)(" + s2 + ");\n");
  } else {
    return (pad + "return " + s2 + ";\n");
  }
}

/** Format a single C++20 local binding, widening mutable `nullptr` to `AlVal` and marking `_`-prefixed bindings `[[maybe_unused]]`. */
export function xarCppEmitLetLine(nm: unknown, rstr: unknown, tyS: unknown, isMut: unknown, isU: unknown, isUnused: unknown, pad: unknown): unknown {
  const r2 = xarIndentCont(rstr, pad);
  const muPfx = (al_truthy(isUnused) ? "[[maybe_unused]] " : "");
  const cPfx = (al_truthy(isMut) ? "" : "const ");
  const ucmt = (al_truthy(isU) ? " // !unique" : "");
  if (al_equal(nm, "_")) {
    return (pad + "(void)(" + r2 + ");" + ucmt + "\n");
  } else if ((!(tyS === null))) {
    return (pad + muPfx + cPfx + tyS + " " + nm + " = " + r2 + ";" + ucmt + "\n");
  } else if ((al_truthy(isMut) && al_equal(rstr, "nullptr"))) {
    return (pad + muPfx + "AlVal " + nm + " = nullptr;" + ucmt + "\n");
  } else {
    return (pad + muPfx + cPfx + "auto " + nm + " = " + r2 + ";" + ucmt + "\n");
  }
}

/** Check whether an expression is a call to a prescanned `-> (? T)` function so unannotated `let` bindings track `std::optional<>` for narrowing. */
export function xarCppExprIsOptCallP(e: unknown, env: unknown, stbl: unknown): unknown {
  if (((stbl === null) || (!(pairp(e) && symbolp(head(e)))))) {
    return null;
  } else {
    const ofns = stbl.get("__cpp_fn_opt");
    if ((ofns === null)) {
      return null;
    } else {
      const hn = al_str(head(e));
      const cm = xarEnvCurmod(env);
      const low = stringDowncase(hn);
      return ((al_bool((!(cm === null))) && al_bool(ofns.has((cm + "/" + low)))) || al_bool(ofns.has(low)));
    }
  }
}

/** Evaluate parallel `let`/`par-let` RHS expressions in the outer scope before allocating fresh C++20 names. */
export function xarCppLetPrepLoop(bnds: unknown, _body: unknown, outerEnv: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return [reverse(acc), env, stbl];
  } else {
    const b = head(bnds);
    const lhs = (pairp(b) ? head(b) : b);
    const rhs = ((pairp(b) && pairp(tail(b))) ? head(tail(b)) : null);
    const [sym_2, hasTy, ty] = xarSplitLetLhs(lhs);
    const tyS = (al_truthy(hasTy) ? xarCppRenderType(ty, xarEnvKw(env), outerEnv, stbl) : null);
    const rstr = (
      (!(tyS === null))
        ? xarCppRenderTypedExpr(rhs, tyS, outerEnv, stbl)
        : xarCppRenderExpr(rhs, outerEnv, stbl)
    );
    const isMut = xarCppSymMutInP(sym_2, stbl);
    const isU = (al_truthy(hasTy) ? xarTyIsUniqueP(ty) : null);
    const isUnused = xarCppUnderPrefixedP(sym_2);
    const isBx = ((tyS === null) ? xarCppExprIsBoxedP(rhs, outerEnv, stbl) : null);
    const isOpt = (
      (tyS === null)
        ? ((!al_truthy(isBx)) ? xarCppExprIsOptCallP(rhs, outerEnv, stbl) : null)
        : null
    );
    const isLst = (
      al_truthy(hasTy)
        ? xarCppAlienTyIsListP(ty, outerEnv, stbl)
        : xarCppExprIsListP(rhs, outerEnv, stbl)
    );
    const [nm, env2] = xarCppEnvAllocWild(sym_2, env);
    const stbl1 = (((!(al_equal(nm, "_"))) && stringp(tyS) && (!(stbl === null))) ? mapPut(stbl, ("__cpp_ltype_" + nm), tyS) : (((!(al_equal(nm, "_"))) && al_truthy(isBx) && (!(stbl === null))) ? mapPut(stbl, ("__cpp_ltype_" + nm), "AlBox<>") : (((!(al_equal(nm, "_"))) && al_truthy(isOpt) && (!(stbl === null))) ? mapPut(stbl, ("__cpp_ltype_" + nm), "std::optional<>") : stbl)));
    const stbl2 = (
      ((!(al_equal(nm, "_"))) && al_truthy(isLst) && (!(stbl1 === null)))
        ? mapPut(stbl1, ("__cpp_is_list_" + nm), true)
        : stbl1
    );
    return xarCppLetPrepLoop(tail(bnds), _body, outerEnv, env2, stbl2, cons([nm, rstr, tyS, isMut, isU, isUnused], acc));
  }
}

/** Emit prepared `let`/`par-let` variable declarations at the requested C++20 indentation level. */
export function xarCppEmitLetBnds(pbnds: unknown, lvl: unknown, acc: unknown): unknown {
  if ((pbnds === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const b = head(pbnds);
    const line = xarCppEmitLetLine(al_at(b, 0n), al_at(b, 1n), al_at(b, 2n), al_at(b, 3n), al_at(b, 4n), al_at(b, 5n), xarCppIndent(lvl));
    return xarCppEmitLetBnds(tail(pbnds), lvl, cons(line, acc));
  }
}

/** Emit sequential `let*` bindings in C++20, extending the lexical scope and local type table after each binding. */
export function xarCppLetstarEmitLoop(bnds: unknown, _body: unknown, lvl: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return [env, stbl, bytesConcat(reverse(acc))];
  } else {
    const b = head(bnds);
    const lhs = (pairp(b) ? head(b) : b);
    const rhs = ((pairp(b) && pairp(tail(b))) ? head(tail(b)) : null);
    const [sym_2, hasTy, ty] = xarSplitLetLhs(lhs);
    const tyS = (al_truthy(hasTy) ? xarCppRenderType(ty, xarEnvKw(env), env, stbl) : null);
    const rstr = (
      (!(tyS === null))
        ? xarCppRenderTypedExpr(rhs, tyS, env, stbl)
        : xarCppRenderExpr(rhs, env, stbl)
    );
    const isMut = xarCppSymMutInP(sym_2, stbl);
    const isU = (al_truthy(hasTy) ? xarTyIsUniqueP(ty) : null);
    const isUnused = xarCppUnderPrefixedP(sym_2);
    const isBx = ((tyS === null) ? xarCppExprIsBoxedP(rhs, env, stbl) : null);
    const isOpt = ((tyS === null) ? ((!al_truthy(isBx)) ? xarCppExprIsOptCallP(rhs, env, stbl) : null) : null);
    const isLst = (al_truthy(hasTy) ? xarCppAlienTyIsListP(ty, env, stbl) : xarCppExprIsListP(rhs, env, stbl));
    const [nm, env2] = xarCppEnvAllocWild(sym_2, env);
    const stbl1 = (((!(al_equal(nm, "_"))) && stringp(tyS) && (!(stbl === null))) ? mapPut(stbl, ("__cpp_ltype_" + nm), tyS) : (((!(al_equal(nm, "_"))) && al_truthy(isBx) && (!(stbl === null))) ? mapPut(stbl, ("__cpp_ltype_" + nm), "AlBox<>") : (((!(al_equal(nm, "_"))) && al_truthy(isOpt) && (!(stbl === null))) ? mapPut(stbl, ("__cpp_ltype_" + nm), "std::optional<>") : stbl)));
    const stbl2 = (
      ((!(al_equal(nm, "_"))) && al_truthy(isLst) && (!(stbl1 === null)))
        ? mapPut(stbl1, ("__cpp_is_list_" + nm), true)
        : stbl1
    );
    const line = xarCppEmitLetLine(nm, rstr, tyS, isMut, isU, isUnused, xarCppIndent(lvl));
    return xarCppLetstarEmitLoop(tail(bnds), _body, lvl, env2, stbl2, cons(line, acc));
  }
}

/** Allocate unique C++20 target variable names for `mv-let`/`bind` structured bindings, tracking mutability and discarded `_` slots. */
export function xarCppMvletBindLoop(vars: unknown, env: unknown, stbl: unknown, accN: unknown, accM: unknown, accU: unknown, accDisc: unknown): unknown {
  if ((vars === null)) {
    return [reverse(accN), reverse(accM), reverse(accU), reverse(accDisc), env];
  } else {
    const [sym_2, _ht, _ty] = xarSplitLetLhs(head(vars));
    const isWild = (symbolp(sym_2) && al_equal(al_str(sym_2), "_"));
    const allocSym = (al_truthy(isWild) ? sym("xar_unused") : sym_2);
    const isMut = ((!al_truthy(isWild)) ? xarCppSymMutInP(sym_2, stbl) : null);
    const isUn = (al_truthy(isWild) ? isWild : xarCppUnderPrefixedP(sym_2));
    const [nm, env2] = xarCppEnvAlloc(allocSym, env);
    return xarCppMvletBindLoop(tail(vars), env2, stbl, cons(nm, accN), cons(isMut, accM), cons(isUn, accU), (al_truthy(isWild) ? cons(nm, accDisc) : accDisc));
  }
}

/** Check whether any boolean in a list is truthy. */
export function xarCppAnyTrueP(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_truthy(head(xs))) {
    return true;
  } else {
    return xarCppAnyTrueP(tail(xs));
  }
}

/** Emit `(void)nm;` suppression lines for discarded `_` structured-binding slots so `-Werror=unused-variable` never triggers. */
export function xarCppEmitVoidLines(nms: unknown, pad: unknown, acc: unknown): unknown {
  if ((nms === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xarCppEmitVoidLines(tail(nms), pad, cons((pad + "(void)" + head(nms) + ";\n"), acc));
  }
}

/** Emit individual `const auto v = e;` (or `auto v = e;`) bindings when `mv-let`/`bind` unpacks a direct `(values ...)` producer, evaluating any surplus values for side effects. */
export function xarCppEmitMvletDirect(nms: unknown, muts: unknown, unuses: unknown, vars: unknown, exprs: unknown, pad: unknown, acc: unknown): unknown {
  if ((exprs === null)) {
    return bytesConcat(reverse(acc));
  } else if ((nms === null)) {
    return xarCppEmitMvletDirect(null, null, null, null, tail(exprs), pad, cons((pad + "(void)(" + xarIndentCont(head(exprs), pad) + ");\n"), acc));
  } else {
    const [sym_2, _ht, _ty] = xarSplitLetLhs(head(vars));
    const isWild = (symbolp(sym_2) && al_equal(al_str(sym_2), "_"));
    const e2 = xarIndentCont(head(exprs), pad);
    const line = (
      al_truthy(isWild)
        ? (pad + "(void)(" + e2 + ");\n")
        : (() => {
          const mu = (al_truthy(head(unuses)) ? "[[maybe_unused]] " : "");
          const cp = (al_truthy(head(muts)) ? "" : "const ");
          if ((al_truthy(head(muts)) && al_equal(head(exprs), "nullptr"))) {
            return (pad + mu + "AlVal " + head(nms) + " = nullptr;\n");
          } else {
            return (pad + mu + cp + "auto " + head(nms) + " = " + e2 + ";\n");
          }
        })()
    );
    return xarCppEmitMvletDirect(tail(nms), tail(muts), tail(unuses), tail(vars), tail(exprs), pad, cons(line, acc));
  }
}

/** Test whether `prod` is a scalar literal that can never evaluate to a multi-value `std::tuple`. */
export function xarCppScalarLitP(prod: unknown): unknown {
  return (
    al_bool((prod === null)) ||
    (al_eq(prod, true) || (numberp(prod) || (f64p(prod) || stringp(prod))))
  );
}

/** Emit a C++20 `bind`/`mv-let` binding: 1-var `bind` unwraps `std::tuple` via `al_first_val` while passing scalars through, direct bindings for `(values ...)`, or structured binding with `setq` mutability. */
export function xarCppEmitMvlet(vars: unknown, prod: unknown, lvl: unknown, env: unknown, stbl: unknown): unknown {
  const pad = xarCppIndent(lvl);
  if (((vars === null) || (!al_truthy(xarProperListP(vars))))) {
    return [env, stbl, xarCppEmitRetStr(xarCppRenderExpr(prod, env, stbl), "void", lvl, null)];
  } else if ((tail(vars) === null)) {
    const [sym_2, hasTy, ty] = xarSplitLetLhs(head(vars));
    const tyS = (al_truthy(hasTy) ? xarCppRenderType(ty, xarEnvKw(env), env, stbl) : null);
    const isMut = xarCppSymMutInP(sym_2, stbl);
    const isU = (al_truthy(hasTy) ? xarTyIsUniqueP(ty) : null);
    const isUn = xarCppUnderPrefixedP(sym_2);
    const [nm, env2] = xarCppEnvAllocWild(sym_2, env);
    const stbl2 = (
      ((!(al_equal(nm, "_"))) && stringp(tyS) && (!(stbl === null)))
        ? mapPut(stbl, ("__cpp_ltype_" + nm), tyS)
        : stbl
    );
    if ((pairp(prod) && symbolp(head(prod)) && al_eq(head(prod), sym("values")))) {
      const vargs = tail(prod);
      const e0 = (pairp(vargs) ? (
        (!(tyS === null))
          ? xarCppRenderTypedExpr(head(vargs), tyS, env, stbl)
          : xarCppRenderExpr(head(vargs), env, stbl)
      ) : ((!(tyS === null)) ? xarCppRenderTypedExpr(null, tyS, env, stbl) : "nullptr"));
      const extras = (
        (pairp(vargs) && pairp(tail(vargs)))
          ? xarCppEmitMvletDirect(null, null, null, null, xarCppRenderExprList(tail(vargs), env, stbl, null), pad, null)
          : ""
      );
      return [env2, stbl2, (xarCppEmitLetLine(nm, e0, tyS, isMut, isU, isUn, pad) + extras)];
    } else {
      const rstr0 = (
        (!(tyS === null))
          ? xarCppRenderTypedExpr(prod, tyS, env, stbl)
          : xarCppRenderExpr(prod, env, stbl)
      );
      const noWrap = al_or(xarCppScalarLitP(prod), () => (al_equal(rstr0, "{}") || al_equal(rstr0, "std::nullopt")));
      const rstr = (al_truthy(noWrap) ? rstr0 : ("al_first_val(" + rstr0 + ")"));
      return [env2, stbl2, xarCppEmitLetLine(nm, rstr, tyS, isMut, isU, isUn, pad)];
    }
  } else {
    const [nms, muts, unuses, discs, env2] = xarCppMvletBindLoop(vars, env, stbl, null, null, null, null);
    if ((pairp(prod) &&
      symbolp(head(prod)) &&
      al_eq(head(prod), sym("values")) &&
      (xarProperListLen(tail(prod)) >= xarProperListLen(nms)))) {
      return [env2, stbl, xarCppEmitMvletDirect(nms, muts, unuses, vars, xarCppRenderExprList(tail(prod), env, stbl, null), pad, null)];
    } else {
      const rawRhs = (
        al_truthy(xarCppCompoundFormP(prod))
          ? xarCppRenderIifeRet(prod, xarCppTupleAlvalLoop(xarProperListLen(nms), null), true, env, stbl)
          : xarCppRenderExpr(prod, env, stbl)
      );
      const rhs = xarIndentCont(rawRhs, pad);
      const anyMut = xarCppAnyTrueP(muts);
      const cPfx = (al_truthy(anyMut) ? "" : "const ");
      const voids = xarCppEmitVoidLines(discs, pad, null);
      return [env2, stbl, (pad + cPfx + "auto [" + stringJoin(nms, ", ") + "] = " + rhs + ";\n" + voids)];
    }
  }
}

/** Check whether an outer `(...)` pair spans the entire string `s` (matching depth stays > 0 until the final byte). */
export function xarCppWrappedParensLoop(s: unknown, i: unknown, last: unknown, depth: unknown, inStr: unknown, esc: unknown): unknown {
  if ((i >= last)) {
    return al_bool((depth === 1n));
  } else {
    const c = al_at(s, i);
    if (al_truthy(inStr)) {
      if (al_truthy(esc)) {
        return xarCppWrappedParensLoop(s, al_wrap((i + 1n)), last, depth, true, null);
      } else if ((c === 92n)) {
        return xarCppWrappedParensLoop(s, al_wrap((i + 1n)), last, depth, true, true);
      } else if ((c === 34n)) {
        return xarCppWrappedParensLoop(s, al_wrap((i + 1n)), last, depth, null, null);
      } else {
        return xarCppWrappedParensLoop(s, al_wrap((i + 1n)), last, depth, true, null);
      }
    } else if ((c === 34n)) {
      return xarCppWrappedParensLoop(s, al_wrap((i + 1n)), last, depth, true, null);
    } else if ((c === 40n)) {
      return xarCppWrappedParensLoop(s, al_wrap((i + 1n)), last, al_wrap((depth + 1n)), null, null);
    } else if ((c === 41n)) {
      const nd = al_wrap((depth - 1n));
      if ((nd <= 0n)) {
        return null;
      } else {
        return xarCppWrappedParensLoop(s, al_wrap((i + 1n)), last, nd, null, null);
      }
    } else {
      return xarCppWrappedParensLoop(s, al_wrap((i + 1n)), last, depth, null, null);
    }
  }
}

/** Strip redundant outermost `(...)` around an `if`/`while` condition so Clang `-Werror=parentheses-equality` never triggers. */
export function xarCppStripOuterParens(s: unknown): unknown {
  const n = al_len(s);
  if (((n >= 2n) &&
    (al_at(s, 0n) === 40n) &&
    (al_at(s, al_wrap((n - 1n))) === 41n) &&
    al_truthy(xarCppWrappedParensLoop(s, 1n, al_wrap((n - 1n)), 1n, null, null)))) {
    return xarCppStripOuterParens(al_sub(s, 1n, al_wrap((n - 1n))));
  } else {
    return s;
  }
}

/** Render nested `(if ...)` trees as flat C++20 `if (...) { ... } else if (...) { ... } else { ... }` chains. */
export function xarCppRenderIfChain(tst: unknown, thn: unknown, els: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, isFirst: unknown, multiRet: unknown, acc: unknown): unknown {
  const pad = xarCppIndent(lvl);
  const cstr = xarIndentCont(xarCppStripOuterParens(xarCppRenderCond(tst, env, stbl)), pad);
  const hdr = (pad + (al_truthy(isFirst) ? "if (" : "} else if (") + cstr + ") {\n");
  const thnS = xarCppRenderStmts([thn], mode, al_wrap((lvl + 1n)), env, stbl, multiRet, null);
  const acc1 = cons(thnS, cons(hdr, acc));
  if ((pairp(els) &&
    symbolp(head(els)) &&
    al_eq(head(els), sym("if")) &&
    (xarProperListLen(tail(els)) >= 2n))) {
    const ea = tail(els);
    const et = head(ea);
    const eth = head(tail(ea));
    const eel = (pairp(tail(tail(ea))) ? head(tail(tail(ea))) : null);
    return xarCppRenderIfChain(et, eth, eel, mode, lvl, env, stbl, null, multiRet, acc1);
  } else if (((els === null) && al_equal(mode, "void"))) {
    return bytesConcat(reverse(cons((pad + "}\n"), acc1)));
  } else if (((els === null) && al_equal(mode, "ret-typed"))) {
    const ehdr = (pad + "} else {\n");
    return bytesConcat(
      reverse(
        cons(
          (pad + "}\n"),
          cons(xarCppEmitNilFallback(mode, al_wrap((lvl + 1n)), env, stbl, multiRet), cons(ehdr, acc1))
        )
      )
    );
  } else {
    const ehdr = (pad + "} else {\n");
    const elsS = xarCppRenderStmts([els], mode, al_wrap((lvl + 1n)), env, stbl, multiRet, null);
    return bytesConcat(reverse(cons((pad + "}\n"), cons(elsS, cons(ehdr, acc1)))));
  }
}

/** Render `(cond ...)` clauses as C++20 `if / else if / else` statements, preserving single-eval test-only clauses. */
export function xarCppRenderCondChain(clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, isFirst: unknown, multiRet: unknown, acc: unknown): unknown {
  if ((clauses === null)) {
    if ((!(al_equal(mode, "void")))) {
      const pad = xarCppIndent(lvl);
      const tail_2 = (
        al_truthy(isFirst)
          ? xarCppEmitNilFallback(mode, lvl, env, stbl, multiRet)
          : (pad + "} else {\n" + xarCppEmitNilFallback(mode, al_wrap((lvl + 1n)), env, stbl, multiRet) + pad + "}\n")
      );
      return bytesConcat(reverse(cons(tail_2, acc)));
    } else if (al_truthy(isFirst)) {
      return bytesConcat(reverse(acc));
    } else {
      return bytesConcat(reverse(cons((xarCppIndent(lvl) + "}\n"), acc)));
    }
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarCppRenderCondChain(rem, mode, lvl, env, stbl, isFirst, multiRet, acc);
    } else {
      const tst = head(cl);
      const noBody = al_bool((tail(cl) === null));
      const body = (al_truthy(noBody) ? [tst] : tail(cl));
      const isElse = (
        (al_eq(tst, true) && al_bool((xarEnvRmap(env).get("t") === null))) ||
        (pairp(tst) && (al_eq(head(tst), sym("quote")) && al_eq(head(tail(tst)), true)))
      );
      const pad = xarCppIndent(lvl);
      if (al_truthy(isElse)) {
        if (al_truthy(isFirst)) {
          return bytesConcat(reverse(cons(xarCppRenderStmts(body, mode, lvl, env, stbl, multiRet, null), acc)));
        } else {
          const hdr = (pad + "} else {\n");
          const bstr = xarCppRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, multiRet, null);
          return bytesConcat(reverse(cons((pad + "}\n"), cons(bstr, cons(hdr, acc)))));
        }
      } else if (al_truthy(noBody)) {
        const [cv, env2] = xarCppEnvAlloc(sym("xar_cond"), env);
        const tstr = xarIndentCont(xarCppRenderExpr(tst, env, stbl), pad);
        const tchk = (
          al_truthy(xarCppExprIsListP(tst, env, stbl))
            ? ("!al_list_empty(" + cv + ")")
            : ("al_truthy(" + cv + ")")
        );
        const hdr = (pad + (al_truthy(isFirst) ? "if (" : "} else if (") + "const auto " + cv + " = " + tstr + "; " + tchk + ") {\n");
        const bstr = xarCppEmitRetStr(cv, mode, al_wrap((lvl + 1n)), multiRet);
        return xarCppRenderCondChain(rem, mode, lvl, env2, stbl, null, multiRet, cons(bstr, cons(hdr, acc)));
      } else {
        const cstr = xarIndentCont(xarCppStripOuterParens(xarCppRenderCond(tst, env, stbl)), pad);
        const hdr = (pad + (al_truthy(isFirst) ? "if (" : "} else if (") + cstr + ") {\n");
        const bstr = xarCppRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, multiRet, null);
        return xarCppRenderCondChain(rem, mode, lvl, env, stbl, null, multiRet, cons(bstr, cons(hdr, acc)));
      }
    }
  }
}

/** Check whether every non-default key in a `(case ...)` clause list is a unique 64-bit integer safe for C++ `switch`. */
export function xarCppCaseKeysIntP(ks: unknown, seen: unknown): unknown {
  if ((ks === null)) {
    return [true, seen];
  } else if ((!pairp(ks))) {
    return [null, seen];
  } else if ((numberp(head(ks)) &&
    (head(ks) <= 9223372036854775807n) &&
    (head(ks) >= -9223372036854775808n) &&
    (!seen.has(al_str(head(ks)))))) {
    return xarCppCaseKeysIntP(tail(ks), mapPut(seen, al_str(head(ks)), true));
  } else {
    return [null, seen];
  }
}

/** Check whether all clauses in a `(case ...)` expression can be lowered to a native C++ `switch`. */
export function xarCppCaseAllIntP(clauses: unknown, seen: unknown, hasKey: unknown): unknown {
  if ((clauses === null)) {
    return hasKey;
  } else {
    const cl = head(clauses);
    if ((!pairp(cl))) {
      return xarCppCaseAllIntP(tail(clauses), seen, hasKey);
    } else {
      const kpat = head(cl);
      if (al_truthy(xarCaseDefaultP(kpat))) {
        return hasKey;
      } else {
        const keys = xarCaseKeys(kpat);
        const [ok, seen2] = xarCppCaseKeysIntP(keys, seen);
        if (al_truthy(ok)) {
          return xarCppCaseAllIntP(tail(clauses), seen2, (al_truthy(hasKey) ? hasKey : al_bool((!(keys === null)))));
        } else {
          return null;
        }
      }
    }
  }
}

/** Emit `case K:` labels for a list of integer keys inside a C++20 `switch` statement. */
export function xarCppSwitchCaseLabels(ks: unknown, pad: unknown, acc: unknown): unknown {
  if ((!pairp(ks))) {
    return bytesConcat(reverse(acc));
  } else {
    return xarCppSwitchCaseLabels(tail(ks), pad, cons((pad + "case " + xarCppIntLit(head(ks)) + ":\n"), acc));
  }
}

/** Split `(case ...)` clauses into non-default integer clauses and an optional default clause body. */
export function xarCppSplitCaseDefault(clauses: unknown, acc: unknown): unknown {
  if ((clauses === null)) {
    return [reverse(acc), null, null];
  } else {
    const cl = head(clauses);
    if ((!pairp(cl))) {
      return xarCppSplitCaseDefault(tail(clauses), acc);
    } else if (al_truthy(xarCaseDefaultP(head(cl)))) {
      return [reverse(acc), true, ((tail(cl) === null) ? [null] : tail(cl))];
    } else {
      return xarCppSplitCaseDefault(tail(clauses), cons(cl, acc));
    }
  }
}

/** Emit C++20 `switch` `case`/`default` arms with `{ ... break; }` scoping and optional `hit-var` tracking. */
export function xarCppRenderSwitchClausesOpt(clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, hasDef: unknown, multiRet: unknown, hitVar: unknown, emitBreakDef: unknown, acc: unknown): unknown {
  if ((clauses === null)) {
    const acc2 = (al_truthy(emitBreakDef) ? cons((xarCppIndent(lvl) + "default: break;\n"), acc) : (((!al_truthy(hasDef)) && (!(al_equal(mode, "void")))) ? cons(
      (xarCppIndent(lvl) + "default: {\n" + xarCppEmitNilFallback(mode, al_wrap((lvl + 1n)), env, stbl, multiRet) + xarCppIndent(lvl) + "}\n"),
      acc
    ) : acc));
    return bytesConcat(reverse(acc2));
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarCppRenderSwitchClausesOpt(rem, mode, lvl, env, stbl, hasDef, multiRet, hitVar, emitBreakDef, acc);
    } else {
      const kpat = head(cl);
      const body = ((tail(cl) === null) ? [null] : tail(cl));
      const isElse = xarCaseDefaultP(kpat);
      const pad = xarCppIndent(lvl);
      const pad1 = xarCppIndent(al_wrap((lvl + 1n)));
      const keys = (al_truthy(isElse) ? null : xarCaseKeys(kpat));
      if (((!al_truthy(isElse)) && (keys === null))) {
        return xarCppRenderSwitchClausesOpt(rem, mode, lvl, env, stbl, hasDef, multiRet, hitVar, emitBreakDef, acc);
      } else if ((al_truthy(isElse) && al_truthy(hasDef))) {
        return xarCppRenderSwitchClausesOpt(null, mode, lvl, env, stbl, hasDef, multiRet, hitVar, emitBreakDef, acc);
      } else {
        const lbl = (
          al_truthy(isElse)
            ? (pad + "default: {\n")
            : (xarCppSwitchCaseLabels(keys, pad, null) + pad + "{\n")
        );
        const mark = ((hitVar === null) ? "" : (pad1 + hitVar + " = true;\n"));
        const bstr = xarCppRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, multiRet, null);
        const brk = (al_equal(mode, "void") ? (pad1 + "break;\n") : "");
        const arm = (lbl + mark + bstr + brk + pad + "}\n");
        return xarCppRenderSwitchClausesOpt((al_truthy(isElse) ? null : rem), mode, lvl, env, stbl, (al_truthy(hasDef) ? hasDef : isElse), multiRet, hitVar, emitBreakDef, cons(arm, acc));
      }
    }
  }
}

/** Build an `||`-joined C++20 equality test comparing `kv` against each non-integer `case` key. */
export function xarCppCaseIfCond(kv: unknown, keys: unknown, acc: unknown): unknown {
  if ((!pairp(keys))) {
    return stringJoin(reverse(acc), " || ");
  } else {
    return xarCppCaseIfCond(kv, tail(keys), cons(("al_equal(" + kv + ", " + xarCppRenderQuote(head(keys)) + ")"), acc));
  }
}

/** Emit C++20 `if / else if / else` arms for `(case ...)` forms with symbol, string, or mixed keys. */
export function xarCppRenderCaseIfClauses(kv: unknown, clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, isFirst: unknown, multiRet: unknown, acc: unknown): unknown {
  if ((clauses === null)) {
    if ((!(al_equal(mode, "void")))) {
      const pad = xarCppIndent(lvl);
      const tail_2 = (
        al_truthy(isFirst)
          ? xarCppEmitNilFallback(mode, lvl, env, stbl, multiRet)
          : (pad + "} else {\n" + xarCppEmitNilFallback(mode, al_wrap((lvl + 1n)), env, stbl, multiRet) + pad + "}\n")
      );
      return bytesConcat(reverse(cons(tail_2, acc)));
    } else if (al_truthy(isFirst)) {
      return bytesConcat(reverse(acc));
    } else {
      return bytesConcat(reverse(cons((xarCppIndent(lvl) + "}\n"), acc)));
    }
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarCppRenderCaseIfClauses(kv, rem, mode, lvl, env, stbl, isFirst, multiRet, acc);
    } else {
      const kpat = head(cl);
      const body = ((tail(cl) === null) ? [null] : tail(cl));
      const isElse = xarCaseDefaultP(kpat);
      const pad = xarCppIndent(lvl);
      const keys = (al_truthy(isElse) ? null : xarCaseKeys(kpat));
      if (((!al_truthy(isElse)) && (keys === null))) {
        return xarCppRenderCaseIfClauses(kv, rem, mode, lvl, env, stbl, isFirst, multiRet, acc);
      } else if (al_truthy(isElse)) {
        if (al_truthy(isFirst)) {
          return bytesConcat(reverse(cons(xarCppRenderStmts(body, mode, lvl, env, stbl, multiRet, null), acc)));
        } else {
          const hdr = (pad + "} else {\n");
          const bstr = xarCppRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, multiRet, null);
          return bytesConcat(reverse(cons((pad + "}\n"), cons(bstr, cons(hdr, acc)))));
        }
      } else {
        const cstr = xarCppCaseIfCond(kv, keys, null);
        const hdr = (pad + (al_truthy(isFirst) ? "if (" : "} else if (") + cstr + ") {\n");
        const bstr = xarCppRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, multiRet, null);
        return xarCppRenderCaseIfClauses(kv, rem, mode, lvl, env, stbl, null, multiRet, cons(bstr, cons(hdr, acc)));
      }
    }
  }
}

/** Check whether a `case` key expression is statically known to have a C++20 integral type (no `al_is_int` runtime guard needed). */
export function xarCppStaticIntKeyP(key: unknown, kstr: unknown, env: unknown, stbl: unknown): unknown {
  if (numberp(key)) {
    return true;
  } else if ((symbolp(key) && (!(stbl === null)))) {
    const lt = xarCppResolveAlias(stbl.get(("__cpp_ltype_" + kstr)), env, stbl);
    return (
      al_equal(lt, "int64_t") ||
      (
        al_equal(lt, "int32_t") ||
        (al_equal(lt, "uint32_t") || (al_equal(lt, "uint64_t") || al_equal(lt, "uint8_t")))
      )
    );
  } else {
    return null;
  }
}

/** Render `(case ...)` as a native C++20 `switch` for integer keys (guarded by `al_is_int` on dynamic `AlVal` keys) or `if`/`else if`. */
export function xarCppRenderCaseStmt(key: unknown, clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, multiRet: unknown): unknown {
  const pad = xarCppIndent(lvl);
  const pad1 = xarCppIndent(al_wrap((lvl + 1n)));
  const kstr = xarIndentCont(xarCppRenderExpr(key, env, stbl), pad);
  const [kv, env2] = xarCppEnvAlloc(sym("xar_case_k"), env);
  if (al_truthy(xarCppCaseAllIntP(clauses, new Map(), null))) {
    if (al_truthy(xarCppStaticIntKeyP(key, kstr, env, stbl))) {
      return (pad + "const auto " + kv + " = " + kstr + ";\n" + pad + "switch (al_int(" + kv + ")) {\n" + xarCppRenderSwitchClausesOpt(clauses, mode, al_wrap((lvl + 1n)), env2, stbl, null, multiRet, null, null, null) + pad + "}\n");
    } else {
      const [intCls, hasDef, defBody] = xarCppSplitCaseDefault(clauses, null);
      if (al_equal(mode, "void")) {
        if (al_truthy(hasDef)) {
          const [hv, env3] = xarCppEnvAlloc(sym("xar_case_hit"), env2);
          return (pad + "const auto " + kv + " = " + kstr + ";\n" + pad + "bool " + hv + " = false;\n" + pad + "if (al_is_int(" + kv + ")) {\n" + pad1 + "switch (al_int(" + kv + ")) {\n" + xarCppRenderSwitchClausesOpt(intCls, mode, al_wrap((lvl + 2n)), env3, stbl, true, multiRet, hv, true, null) + pad1 + "}\n" + pad + "}\n" + pad + "if (!" + hv + ") {\n" + xarCppRenderStmts(defBody, mode, al_wrap((lvl + 1n)), env3, stbl, multiRet, null) + pad + "}\n");
        } else {
          return (pad + "const auto " + kv + " = " + kstr + ";\n" + pad + "if (al_is_int(" + kv + ")) {\n" + pad1 + "switch (al_int(" + kv + ")) {\n" + xarCppRenderSwitchClausesOpt(intCls, mode, al_wrap((lvl + 2n)), env2, stbl, true, multiRet, null, true, null) + pad1 + "}\n" + pad + "}\n");
        }
      } else {
        return (pad + "const auto " + kv + " = " + kstr + ";\n" + pad + "if (al_is_int(" + kv + ")) {\n" + pad1 + "switch (al_int(" + kv + ")) {\n" + xarCppRenderSwitchClausesOpt(intCls, mode, al_wrap((lvl + 2n)), env2, stbl, true, multiRet, null, true, null) + pad1 + "}\n" + pad + "}\n" + (
          al_truthy(hasDef)
            ? xarCppRenderStmts(defBody, mode, lvl, env2, stbl, multiRet, null)
            : xarCppEmitNilFallback(mode, lvl, env2, stbl, multiRet)
        ));
      }
    }
  } else {
    return (pad + "const auto " + kv + " = " + kstr + ";\n" + xarCppRenderCaseIfClauses(kv, clauses, mode, lvl, env2, stbl, true, multiRet, null));
  }
}

/** Render `(match ...)` in C++20 by binding the scrutinee once by value (`const auto`) and emitting `std::get_if`/`al_get_if` chains. */
export function xarCppRenderMatchStmt(scrut: unknown, clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, multiRet: unknown): unknown {
  const pad = xarCppIndent(lvl);
  const sstr = xarIndentCont(xarCppRenderExpr(scrut, env, stbl), pad);
  const isAdt = xarMatchAdtInP(clauses, env, stbl);
  const [mv, env2] = xarCppEnvAlloc(sym("xar_m"), env);
  const slt = ((symbolp(scrut) && (!(stbl === null))) ? stbl.get(("__cpp_ltype_" + sstr)) : null);
  const stbl1 = (stringp(slt) ? mapPut(stbl, ("__cpp_ltype_" + mv), slt) : stbl);
  const stbl2 = (
    ((!(stbl1 === null)) && al_truthy(xarCppExprIsListP(scrut, env, stbl)))
      ? mapPut(stbl1, ("__cpp_is_list_" + mv), true)
      : stbl1
  );
  const mstr = xarCppRenderMatchClauses(mv, clauses, mode, lvl, env2, stbl2, isAdt, multiRet);
  const bindS = (
    (!(al_truthy(xarStrContainsP(mstr, mv))))
      ? (pad + "(void)(" + sstr + ");\n")
      : (pad + "const auto " + mv + " = " + sstr + ";\n")
  );
  return (bindS + mstr);
}

/** Render `(recv-match ...)` in C++20 using `al_recv()` or `al_recv_timeout(...)`. */
export function xarCppRenderRecvMatchStmt(clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, multiRet: unknown): unknown {
  const [pcls, hasAfter, toE, abody] = xarSplitRecvClauses(clauses, null);
  const pad = xarCppIndent(lvl);
  const isAdt = xarMatchAdtInP(pcls, env, stbl);
  if ((!al_truthy(hasAfter))) {
    const [mv, env2] = xarCppEnvAlloc(sym("xar_msg"), env);
    return (pad + "const auto " + mv + " = al_recv(); // recv-match\n" + (
      (pcls === null)
        ? xarCppEmitNilFallback(mode, lvl, env, stbl, multiRet)
        : xarCppRenderMatchClauses(mv, pcls, mode, lvl, env2, stbl, isAdt, multiRet)
    ));
  } else {
    const [msgv, env1] = xarCppEnvAlloc(sym("xar_msg"), env);
    const [mv, env2] = xarCppEnvAlloc(sym("xar_m"), env1);
    const tstr = xarCppRenderExpr(toE, env, stbl);
    const pad1 = xarCppIndent(al_wrap((lvl + 1n)));
    const astr = xarCppRenderStmts(abody, mode, al_wrap((lvl + 1n)), env1, stbl, multiRet, null);
    const mstr = (
      (pcls === null)
        ? xarCppEmitNilFallback(mode, al_wrap((lvl + 1n)), env, stbl, multiRet)
        : xarCppRenderMatchClauses(mv, pcls, mode, al_wrap((lvl + 1n)), env2, stbl, isAdt, multiRet)
    );
    return (pad + "const auto " + msgv + " = al_recv_timeout(" + tstr + "); // recv-match\n" + pad + "if (al_is_null(" + msgv + ")) {\n" + astr + pad + "} else {\n" + ((pcls === null) ? "" : (pad1 + "const auto " + mv + " = al_at_c<1>(" + msgv + ");\n")) + mstr + pad + "}\n");
  }
}

/** Render a sequence of Alien body forms into C++20 statements in `ret`, `ret-typed`, or `void` mode. */
export function xarCppRenderStmts(stmts: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, multiRet: unknown, acc: unknown): unknown {
  if ((stmts === null)) {
    return bytesConcat(reverse(cons(xarCppEmitNilFallback(mode, lvl, env, stbl, multiRet), acc)));
  } else {
    const cur = head(stmts);
    const rem = tail(stmts);
    if (pairp(rem)) {
      const s1 = (
        al_truthy(xarStmtNeedsBlockP(cur, true))
          ? (() => {
            const pad = xarCppIndent(lvl);
            return (pad + "{\n" + xarCppRenderStmts([cur], "void", al_wrap((lvl + 1n)), env, stbl, null, null) + pad + "}\n");
          })()
          : xarCppRenderStmts([cur], "void", lvl, env, stbl, null, null)
      );
      return xarCppRenderStmts(rem, mode, lvl, env, stbl, multiRet, cons(s1, acc));
    } else if ((pairp(cur) && symbolp(head(cur)))) {
      const hn = al_str(head(cur));
      const args = tail(cur);
      if (al_equal(hn, "progn")) {
        if ((args === null)) {
          return bytesConcat(reverse(cons(xarCppEmitNilFallback(mode, lvl, env, stbl, multiRet), acc)));
        } else {
          return xarCppRenderStmts(args, mode, lvl, env, stbl, multiRet, acc);
        }
      } else if (al_equal(hn, "with-arena")) {
        const pad = xarCppIndent(lvl);
        const cbody = ((args === null) ? [null] : args);
        return bytesConcat(
          reverse(
            cons(
              (pad + "// with-arena\n" + xarCppRenderStmts(cbody, mode, lvl, env, stbl, multiRet, null)),
              acc
            )
          )
        );
      } else if ((al_truthy(xarStrEq2(hn, "let", "par-let")) && pairp(args))) {
        const bnds = head(args);
        const body = ((tail(args) === null) ? [null] : tail(args));
        const isPar = al_equal(hn, "par-let");
        const pad = xarCppIndent(lvl);
        if ((!al_truthy(xarProperListP(bnds)))) {
          return xarCppRenderStmts(body, mode, lvl, env, stbl, multiRet, acc);
        } else {
          const [pbnds, env2, stbl2] = xarCppLetPrepLoop(bnds, body, env, env, stbl, null);
          const cmt = (al_truthy(isPar) ? (pad + "// par-let\n") : "");
          const bstr = (cmt + xarCppEmitLetBnds(pbnds, lvl, null));
          return xarCppRenderStmts(body, mode, lvl, env2, stbl2, multiRet, cons(bstr, acc));
        }
      } else if ((al_equal(hn, "let*") && pairp(args))) {
        const bnds = head(args);
        const body = ((tail(args) === null) ? [null] : tail(args));
        if ((!al_truthy(xarProperListP(bnds)))) {
          return xarCppRenderStmts(body, mode, lvl, env, stbl, multiRet, acc);
        } else {
          const [env2, stbl2, bstr] = xarCppLetstarEmitLoop(bnds, body, lvl, env, stbl, null);
          return xarCppRenderStmts(body, mode, lvl, env2, stbl2, multiRet, cons(bstr, acc));
        }
      } else if ((al_truthy(xarStrEq2(hn, "mv-let", "bind")) && pairp(args) && pairp(tail(args)))) {
        const vars = head(args);
        const prod = head(tail(args));
        const body = ((tail(tail(args)) === null) ? [null] : tail(tail(args)));
        const [env2, stbl2, bstr] = xarCppEmitMvlet(vars, prod, lvl, env, stbl);
        return xarCppRenderStmts(body, mode, lvl, env2, stbl2, multiRet, cons(bstr, acc));
      } else if (al_equal(hn, "if")) {
        const n = xarProperListLen(args);
        if ((n < 2n)) {
          return bytesConcat(reverse(cons(xarCppEmitNilFallback(mode, lvl, env, stbl, multiRet), acc)));
        } else {
          const tst = head(args);
          const thn = head(tail(args));
          const els = ((n >= 3n) ? head(tail(tail(args))) : null);
          const s = xarCppRenderIfChain(tst, thn, els, mode, lvl, env, stbl, true, multiRet, null);
          return bytesConcat(reverse(cons(s, acc)));
        }
      } else if (al_equal(hn, "cond")) {
        return bytesConcat(reverse(cons(xarCppRenderCondChain(args, mode, lvl, env, stbl, true, multiRet, null), acc)));
      } else if (al_equal(hn, "->>")) {
        return xarCppRenderStmts([xarDesugarThread(args, env)], mode, lvl, env, stbl, multiRet, acc);
      } else if ((al_equal(hn, "case") && pairp(args))) {
        return bytesConcat(reverse(cons(xarCppRenderCaseStmt(head(args), tail(args), mode, lvl, env, stbl, multiRet), acc)));
      } else if ((al_equal(hn, "match") && pairp(args))) {
        return bytesConcat(reverse(cons(xarCppRenderMatchStmt(head(args), tail(args), mode, lvl, env, stbl, multiRet), acc)));
      } else if ((al_equal(hn, "recv-match") && pairp(args))) {
        return bytesConcat(reverse(cons(xarCppRenderRecvMatchStmt(args, mode, lvl, env, stbl, multiRet), acc)));
      } else if (al_equal(hn, "error")) {
        const pad = xarCppIndent(lvl);
        const vals = xarCppRenderExprList(args, env, stbl, null);
        const argS = al_list_head_or(vals, "\"error\"");
        return bytesConcat(reverse(cons((pad + "throw std::runtime_error(al_str(" + argS + "));\n"), acc)));
      } else if ((al_equal(hn, "setq") && (xarProperListLen(args) === 2n) && symbolp(head(args)))) {
        const pad = xarCppIndent(lvl);
        const vnm = xarCppEnvLookup(al_str(head(args)), env, stbl);
        const val = xarIndentCont(xarCppRenderExpr(head(tail(args)), env, stbl), pad);
        const asgn = (pad + vnm + " = " + val + ";\n");
        const tail_2 = (al_equal(mode, "void") ? "" : (pad + "return " + vnm + ";\n"));
        return bytesConcat(reverse(cons((asgn + tail_2), acc)));
      } else if ((al_equal(hn, "while") && pairp(args))) {
        const pad = xarCppIndent(lvl);
        const cstr = xarIndentCont(xarCppStripOuterParens(xarCppRenderCond(head(args), env, stbl)), pad);
        const bstr = xarCppRenderStmts(tail(args), "void", al_wrap((lvl + 1n)), env, stbl, null, null);
        const loopS = (pad + "while (" + cstr + ") {\n" + bstr + pad + "}\n");
        const tail_2 = (al_equal(mode, "void") ? "" : xarCppEmitNilFallback(mode, lvl, env, stbl, multiRet));
        return bytesConcat(reverse(cons((loopS + tail_2), acc)));
      } else if (al_equal(hn, "catch-return")) {
        const pad = xarCppIndent(lvl);
        const cap = xarCppCapRef(stbl);
        const cbody = ((args === null) ? [null] : args);
        const stblAny = mapPut(xarCppStblInFn(stbl), "__cpp_cur_ret_ty", null);
        const bstr = xarCppRenderStmts(cbody, "ret", al_wrap((lvl + 1n)), env, stblAny, null, null);
        const call = ("al_catch_return(" + cap + "() -> AlVal {\n" + bstr + pad + "})");
        return bytesConcat(reverse(cons(xarCppEmitRetStr(call, mode, lvl, multiRet), acc)));
      } else if (al_equal(hn, "return-val")) {
        const pad = xarCppIndent(lvl);
        const vstr = ((args === null) ? "nullptr" : xarIndentCont(xarCppRenderExpr(head(args), env, stbl), pad));
        return bytesConcat(reverse(cons((pad + "al_return_val(" + vstr + ");\n"), acc)));
      } else if (al_equal(hn, "values")) {
        const rtyCur = (
          ((!al_truthy(multiRet)) || (stbl === null))
            ? null
            : xarCppResolveAlias(stbl.get("__cpp_cur_ret_ty"), env, stbl)
        );
        const tupEts = xarCppTupleElemTys(rtyCur);
        const vals = (
          (al_truthy(multiRet) && (!(tupEts === null)))
            ? xarCppRenderTupleArgs(args, tupEts, env, stbl, null)
            : xarCppRenderExprList(args, env, stbl, null)
        );
        const n = xarProperListLen(vals);
        const pad = xarCppIndent(lvl);
        if (al_equal(mode, "void")) {
          return bytesConcat(reverse(cons((pad + "(void)al_values(" + xarIndentCont(stringJoin(vals, ", "), pad) + ");\n"), acc)));
        } else if ((n === 0n)) {
          return bytesConcat(reverse(cons(xarCppEmitNilFallback(mode, lvl, env, stbl, multiRet), acc)));
        } else if ((n === 1n)) {
          return bytesConcat(reverse(cons((pad + "return " + xarIndentCont(head(vals), pad) + ";\n"), acc)));
        } else if (al_truthy(multiRet)) {
          return bytesConcat(reverse(cons((pad + "return std::make_tuple(" + xarIndentCont(stringJoin(vals, ", "), pad) + ");\n"), acc)));
        } else {
          return bytesConcat(reverse(cons((pad + "return al_values(" + xarIndentCont(stringJoin(vals, ", "), pad) + ");\n"), acc)));
        }
      } else {
        const estr = (
          al_equal(mode, "void")
            ? xarCppRenderExpr(cur, env, stbl)
            : xarCppRenderRetExpr(cur, env, stbl)
        );
        return bytesConcat(reverse(cons(xarCppEmitRetStr(estr, mode, lvl, multiRet), acc)));
      }
    } else {
      const estr = (
        al_equal(mode, "void")
          ? xarCppRenderExpr(cur, env, stbl)
          : xarCppRenderRetExpr(cur, env, stbl)
      );
      return bytesConcat(reverse(cons(xarCppEmitRetStr(estr, mode, lvl, multiRet), acc)));
    }
  }
}

/** Extract raw parameter name strings matching `xar-cpp-bind-params-loop` order (its `&rest` tail binds one name, macro or not) for unused-parameter detection. */
export function xarCppRawParamNamesLoop(ps: unknown, isMacro: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else if ((pairp(ps) && symbolp(head(ps)) && al_equal(stringDowncase(al_str(head(ps))), "&rest"))) {
    if (pairp(tail(ps))) {
      const [sym_2, _ht, _ty, _hp, _pr] = xarSplitTypedParam(head(tail(ps)));
      return reverse(cons((symbolp(sym_2) ? al_str(sym_2) : "_"), acc));
    } else {
      return reverse(acc);
    }
  } else if (pairp(ps)) {
    const [sym_2, _ht, _ty, _hp, _pr] = xarSplitTypedParam(head(ps));
    return xarCppRawParamNamesLoop(tail(ps), isMacro, cons((symbolp(sym_2) ? al_str(sym_2) : "_"), acc));
  } else if (symbolp(ps)) {
    return reverse(cons(al_str(ps), acc));
  } else {
    return reverse(acc);
  }
}

/** Check whether any type expression in a list mentions a template parameter in `tpset`. */
export function xarTyListMentionsTpsetP(xs: unknown, tpset: unknown): boolean {
  if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xarTyMentionsTpsetP(head(xs), tpset))) {
    return true;
  } else {
    return xarTyListMentionsTpsetP(tail(xs), tpset);
  }
}

/**
 * Check whether a raw type expression mentions any template type parameter in `tpset`, used by
 * C++20 to wrap generic `std::function<...>` parameters in `std::type_identity_t<...>` so lambdas
 * do not block template argument deduction.
 */
export function xarTyMentionsTpsetP(ty: unknown, tpset: unknown): boolean {
  if ((tpset === null)) {
    return null;
  } else if (symbolp(ty)) {
    const [_isb, nm] = xarStripBang(stringDowncase(al_str(ty)));
    return al_bool(tpset.has(nm));
  } else if ((pairp(ty) && symbolp(head(ty)))) {
    const [_isb, hn] = xarStripBang(stringDowncase(al_str(head(ty))));
    if (al_truthy(xarStrEq2(hn, "fn", "function"))) {
      const args = tail(ty);
      return al_or(
        (pairp(args) ? xarTyListMentionsTpsetP(head(args), tpset) : null),
        () => (pairp(args) ? (pairp(tail(args)) ? xarTyMentionsTpsetP(head(tail(args)), tpset) : null) : null)
      );
    } else {
      return xarTyListMentionsTpsetP(tail(ty), tpset);
    }
  } else if (pairp(ty)) {
    return xarTyListMentionsTpsetP(ty, tpset);
  } else {
    return null;
  }
}

/**
 * Render a C++20 parameter type, wrapping `std::function<...>` in `std::type_identity_t<...>` when
 * it references an enclosing template parameter so callers can pass lambdas directly.
 */
export function xarCppRenderParamType(ty: unknown, kw: unknown, env: unknown, stbl: unknown): string {
  const base = xarCppRenderType(ty, kw, env, stbl);
  const tpset = xarEffTpset(null, stbl);
  if ((al_truthy(xarTyIsFnP(ty)) && (!(tpset === null)) && al_truthy(xarTyMentionsTpsetP(ty, tpset)))) {
    return ("std::type_identity_t<" + base + ">");
  } else {
    return base;
  }
}

/**
 * Bind function or lambda parameters into C++20 scope, emitting `auto` for untyped params, typed
 * C++20 names when annotated, and the per-element type of a `&rest` tail its `std::vector<T>`
 * parameter is built from.
 */
export function xarCppBindParamsLoop(ps: unknown, isMacro: unknown, env: unknown, stbl: unknown, accN: unknown, accT: unknown, accP: unknown, accU: unknown): unknown {
  const kw = xarEnvKw(env);
  if ((ps === null)) {
    return [reverse(accN), reverse(accT), null, reverse(accP), reverse(accU), env];
  } else if ((pairp(ps) && symbolp(head(ps)) && al_equal(stringDowncase(al_str(head(ps))), "&rest"))) {
    if (pairp(tail(ps))) {
      const [sym_2, hasTy, ty, hasPred, pred] = xarSplitTypedParam(head(tail(ps)));
      const [nm, env2] = xarCppEnvAllocWild(sym_2, env);
      const tys = (al_truthy(hasTy) ? xarCppRenderType(xarRestElemTy(ty, env, stbl), kw, env, stbl) : "AlVal");
      const naccP = (al_truthy(hasPred) ? cons(pred, accP) : accP);
      return [reverse(cons(nm, accN)), reverse(cons(tys, accT)), true, reverse(naccP), reverse(accU), env2];
    } else {
      return [reverse(accN), reverse(accT), null, reverse(accP), reverse(accU), env];
    }
  } else if (pairp(ps)) {
    const [sym_2, hasTy, ty, hasPred, pred] = xarSplitTypedParam(head(ps));
    const [nm, env2] = xarCppEnvAllocWild(sym_2, env);
    const tys = (al_truthy(hasTy) ? xarCppRenderParamType(ty, kw, env, stbl) : "auto");
    const naccP = (al_truthy(hasPred) ? cons(pred, accP) : accP);
    const naccU = (
      (al_truthy(hasTy) && al_truthy(xarTyIsUniqueP(ty)))
        ? cons((nm + ": " + al_str(ty)), accU)
        : accU
    );
    return xarCppBindParamsLoop(tail(ps), isMacro, env2, stbl, cons(nm, accN), cons(tys, accT), naccP, naccU);
  } else if (symbolp(ps)) {
    const [nm, env2] = xarCppEnvAllocWild(ps, env);
    return [reverse(cons(nm, accN)), reverse(cons("auto", accT)), isMacro, reverse(accP), reverse(accU), env2];
  } else {
    return [reverse(accN), reverse(accT), null, reverse(accP), reverse(accU), env];
  }
}

/** Bind a parameter list in a fresh local used-set and merge those few param names into `top-used` (O(|params|) instead of O(|globals|)). */
export function xarCppBindParams(params: unknown, isMacro: unknown, env0: unknown, stbl: unknown): unknown {
  const topUsed = xarEnvUsed(env0);
  const paramEnv0 = xarEnvWithUsed(env0, new Map());
  const [pnames, ptypes, hasRest, preqs, uniqPs, env1Raw] = xarCppBindParamsLoop(params, isMacro, paramEnv0, stbl, null, null, null, null);
  const env1 = xarEnvWithUsed(env1Raw, xarMergeUsedLoop(mapKeys(xarEnvUsed(env1Raw)), topUsed));
  return [pnames, ptypes, hasRest, preqs, uniqPs, env1];
}

/** Record rendered C++20 parameter types in `stbl` so `match` knows static `std::variant` and struct scrutinees. */
export function xarCppRecordParamTypes(pnames: unknown, ptypes: unknown, stbl: unknown): unknown {
  if (((pnames === null) || (ptypes === null))) {
    return stbl;
  } else {
    const nm = head(pnames);
    const ty = head(ptypes);
    return xarCppRecordParamTypes(tail(pnames), tail(ptypes), (
      (stringp(ty) && (!(al_equal(nm, "_"))))
        ? (
          (al_equal(ty, "AlVal") || al_equal(ty, "auto"))
            ? mapPut(stbl, ("__cpp_vty_" + nm), ty)
            : mapPut(mapPut(stbl, ("__cpp_ltype_" + nm), ty), ("__cpp_vty_" + nm), ty)
        )
        : stbl
    ));
  }
}

/** Record which bound parameters have static Alien `list` types (including `&rest` tails) so `(null xs)` distinguishes empty lists from empty vectors. */
export function xarCppRecordParamLists(pnames: unknown, rawParams: unknown, isMacro: unknown, env: unknown, stbl: unknown): unknown {
  if (((pnames === null) || (rawParams === null))) {
    return stbl;
  } else if ((pairp(rawParams) &&
    symbolp(head(rawParams)) &&
    al_equal(stringDowncase(al_str(head(rawParams))), "&rest"))) {
    const nm = head(pnames);
    if (al_equal(nm, "_")) {
      return stbl;
    } else {
      return mapPut(stbl, ("__cpp_is_list_" + nm), true);
    }
  } else if (pairp(rawParams)) {
    const [_sym, hasTy, ty, _hp, _pr] = xarSplitTypedParam(head(rawParams));
    const nm = head(pnames);
    const st2 = (
      ((!(al_equal(nm, "_"))) && al_truthy(hasTy) && al_truthy(xarCppAlienTyIsListP(ty, env, stbl)))
        ? mapPut(stbl, ("__cpp_is_list_" + nm), true)
        : stbl
    );
    return xarCppRecordParamLists(tail(pnames), tail(rawParams), isMacro, env, st2);
  } else if ((symbolp(rawParams) && al_truthy(isMacro))) {
    const nm = head(pnames);
    if (al_equal(nm, "_")) {
      return stbl;
    } else {
      return mapPut(stbl, ("__cpp_is_list_" + nm), true);
    }
  } else {
    return stbl;
  }
}

/**
 * Format bound parameter names and C++20 types for forward prototypes, collecting a variadic `&rest`
 * tail into one `const std::vector<T>& nm` parameter (`T` is `AlVal` when the tail is untyped) and
 * emitting unnamed types for `_`.
 */
export function xarCppFmtParams(pnames: unknown, ptypes: unknown, hasRest: unknown, acc: unknown): unknown {
  if ((pnames === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const nm = head(pnames);
    const ty = head(ptypes);
    const isLast = al_bool((tail(pnames) === null));
    const restTy = (((ty === null) || al_equal(ty, "auto")) ? "AlVal" : ty);
    const entry = ((al_truthy(hasRest) && al_truthy(isLast)) ? ("const std::vector<" + restTy + ">&" + (al_equal(nm, "_") ? "" : (" " + nm))) : (al_equal(nm, "_") ? ty : (ty + " " + nm)));
    return xarCppFmtParams(tail(pnames), tail(ptypes), hasRest, cons(entry, acc));
  }
}

/** Format parameter declarations for function/lambda definitions, marking unused parameters `[[maybe_unused]]` for `-Werror=unused-parameter` and keeping the typed `&rest` element type the prototype declares. */
export function xarCppFmtParamsDefLoop(pnames: unknown, ptypes: unknown, raws: unknown, hasRest: unknown, usedSyms: unknown, acc: unknown): unknown {
  if ((pnames === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const nm = head(pnames);
    const ty = head(ptypes);
    const raw = (pairp(raws) ? head(raws) : "_");
    const remR = (pairp(raws) ? tail(raws) : null);
    const isLast = al_bool((tail(pnames) === null));
    const restTy = (((ty === null) || al_equal(ty, "auto")) ? "AlVal" : ty);
    const isUnused = (
      al_bool((!(al_equal(nm, "_")))) &&
      (al_bool((!(usedSyms === null))) && al_bool((!usedSyms.has(raw))))
    );
    const mu = (al_truthy(isUnused) ? "[[maybe_unused]] " : "");
    const entry = ((al_truthy(hasRest) && al_truthy(isLast)) ? ((al_equal(nm, "_") ? "" : mu) + "const std::vector<" + restTy + ">&" + (al_equal(nm, "_") ? "" : (" " + nm))) : (al_equal(nm, "_") ? ty : (mu + ty + " " + nm)));
    return xarCppFmtParamsDefLoop(tail(pnames), tail(ptypes), remR, hasRest, usedSyms, cons(entry, acc));
  }
}

/** Format function or lambda definition parameters with `[[maybe_unused]]` on parameters absent from `used-syms`. */
export function xarCppFmtParamsDef(pnames: unknown, ptypes: unknown, rawParams: unknown, hasRest: unknown, usedSyms: unknown, isMacro: unknown): unknown {
  const raws = xarCppRawParamNamesLoop(rawParams, isMacro, null);
  return xarCppFmtParamsDefLoop(pnames, ptypes, raws, hasRest, usedSyms, null);
}

/** Emit `al_assert(..., kind);` statements for function `requires` preconditions or `ensures` postconditions. */
export function xarCppRenderContractAsserts(exprs: unknown, kind: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((exprs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const es = xarCppRenderCond(head(exprs), env, stbl);
    const line = ("  al_assert(" + es + ", \"" + kind + "\");\n");
    return xarCppRenderContractAsserts(tail(exprs), kind, env, stbl, cons(line, acc));
  }
}

/** Emit C++20 `// kind: expr` comments for `decreases` measures or multi-return `ensures` contracts. */
export function xarCppRenderContractComments(exprs: unknown, kind: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((exprs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const es = xarCppSanitizeComment(xarCppRenderExpr(head(exprs), env, stbl), null);
    const line = ("  // " + kind + ": " + es + "\n");
    return xarCppRenderContractComments(tail(exprs), kind, env, stbl, cons(line, acc));
  }
}

/** Inspect a list of `cond`/`case`/`match` clauses for a multi-value `(values ...)` tail arity >= 2. */
export function xarCppClausesValuesArity(clauses: unknown, isMatch: unknown): unknown {
  if ((!pairp(clauses))) {
    return 0n;
  } else {
    const cl = head(clauses);
    const a = ((!pairp(cl)) ? 0n : (al_truthy(isMatch) ? (() => {
      const [_p, _hg, _g, b] = xarSplitMatchClause(cl);
      return xarCppBodyValuesArity(b);
    })() : (pairp(tail(cl)) ? xarCppBodyValuesArity(tail(cl)) : 0n)));
    if ((a >= 2n)) {
      return a;
    } else {
      return xarCppClausesValuesArity(tail(clauses), isMatch);
    }
  }
}

/** Inspect a single expression in tail position to infer multi-return `(values ...)` arity (including `cond`/`case`/`match`). */
export function xarCppExprValuesArity(e: unknown): unknown {
  if ((!(pairp(e) && symbolp(head(e))))) {
    return 0n;
  } else {
    const hn = al_str(head(e));
    const args = tail(e);
    if (al_equal(hn, "values")) {
      return xarProperListLen(args);
    } else if ((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let"))) {
      if ((pairp(args) && pairp(tail(args)))) {
        return xarCppBodyValuesArity(tail(args));
      } else {
        return 0n;
      }
    } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
      if ((pairp(args) && pairp(tail(args)) && pairp(tail(tail(args))))) {
        return xarCppBodyValuesArity(tail(tail(args)));
      } else {
        return 0n;
      }
    } else if ((al_equal(hn, "progn") || al_equal(hn, "with-arena"))) {
      return xarCppBodyValuesArity(args);
    } else if ((al_equal(hn, "if") && (xarProperListLen(args) >= 2n))) {
      const a1 = xarCppExprValuesArity(head(tail(args)));
      if ((a1 >= 2n)) {
        return a1;
      } else if (pairp(tail(tail(args)))) {
        return xarCppExprValuesArity(head(tail(tail(args))));
      } else {
        return 0n;
      }
    } else if (al_equal(hn, "cond")) {
      return xarCppClausesValuesArity(args, null);
    } else if ((al_equal(hn, "case") && pairp(args))) {
      return xarCppClausesValuesArity(tail(args), null);
    } else if ((al_equal(hn, "match") && pairp(args))) {
      return xarCppClausesValuesArity(tail(args), true);
    } else {
      return 0n;
    }
  }
}

/** Inspect a function body's tail expression to infer multi-return `(values ...)` arity when unannotated. */
export function xarCppBodyValuesArity(body: unknown): unknown {
  if ((body === null)) {
    return 0n;
  } else if ((tail(body) === null)) {
    return xarCppExprValuesArity(head(body));
  } else {
    return xarCppBodyValuesArity(tail(body));
  }
}

/** Render the prototype line for a C++20 function or macro, using concrete `std::tuple<AlVal, ...>` (never deduced `auto`) for inferred multi-return. */
export function xarCppRenderDefunProto(form: unknown, kindTag: unknown, env0: unknown, stbl: unknown): unknown {
  const [_fnSym, fnRaw, tparams0] = xarSplitFnHdr(head(tail(form)));
  const [tparams, evars] = xarPartitionTparams(tparams0);
  const params = head(tail(tail(form)));
  const rest = tail(tail(tail(form)));
  const kw = xarEnvKw(env0);
  const cm = xarEnvCurmod(env0);
  const fnName = xarCppFnNameFor(fnRaw, cm, kw);
  const modCtx = xarEnvToModCtx(env0);
  if ((!((params === null) || pairp(params) || symbolp(params)))) {
    return "";
  } else {
    const [tvars, tpset] = xarCppDisambigTparams(tparams, kw, env0, stbl, null);
    const bounds = xarTparamBounds(tparams, xarHdrConstraints(head(tail(form))), null);
    const tdecl = (
      al_truthy(xarAnyBoundsP(bounds))
        ? xarCppTparamsDeclB(tvars, bounds, stbl, kw, null, null)
        : xarCppFmtTparamsDeclOpts(tvars, true, null)
    );
    const evset = ((evars === null) ? null : xarTparamStrsToSet(evars, new Map()));
    const stblTp = xarStblWithEvset(xarStblWithTpset(stbl, tpset), evset);
    const [hasRet, rawRet, _hc, _cs, _rq, _en, _dc, body] = xarSplitDefunPartsEv(rest, evset);
    const [retTyExpr, _hrp, _rpred] = (
  al_truthy(hasRet)
    ? xarSplitRetRefinementTp(rawRet, stblTp, tpset, modCtx)
    : [null, null, null]
);
    const [pnames, ptypes, hasRest, _pr, _up, env1] = xarCppBindParams(params, al_equal(kindTag, "macro"), env0, stblTp);
    const inferredMv = (al_truthy(hasRet) ? 0n : xarCppBodyValuesArity(body));
    const retAnn = (al_truthy(hasRet) ? xarCppRenderRetTypeTp(retTyExpr, kw, env1, stblTp, tpset) : ((inferredMv >= 2n) ? xarCppTupleAlvalLoop(inferredMv, null) : "AlVal"));
    const pstr = xarCppFmtParams(pnames, ptypes, hasRest, null);
    return (tdecl + "[[nodiscard]] " + retAnn + " " + fnName + "(" + pstr + ");\n");
  }
}

/** Collect non-quoted symbols inside a quasiquote template matching `want` (or all when `want` is `nil`), skipping leaf atoms inline. */
export function xarCppCollectQqRefsIn(expr: unknown, depth: unknown, want: unknown, acc: unknown): unknown {
  if ((!pairp(expr))) {
    return acc;
  } else {
    const a = head(expr);
    if ((symbolp(a) &&
      (al_eq(a, sym("unquote")) || al_eq(a, sym("unquote-splicing"))) &&
      pairp(tail(expr)))) {
      if ((depth === 1n)) {
        return xarCppCollectFormRefsIn(head(tail(expr)), want, acc);
      } else {
        return xarCppCollectQqRefsIn(head(tail(expr)), al_wrap((depth - 1n)), want, acc);
      }
    } else if ((symbolp(a) && al_eq(a, sym("quasiquote")) && pairp(tail(expr)))) {
      return xarCppCollectQqRefsIn(head(tail(expr)), al_wrap((depth + 1n)), want, acc);
    } else if (pairp(a)) {
      return xarCppCollectQqRefsIn(tail(expr), depth, want, xarCppCollectQqRefsIn(a, depth, want, acc));
    } else {
      return xarCppCollectQqRefsIn(tail(expr), depth, want, acc);
    }
  }
}

/** Single-pass filtered symbol collector inserting referenced symbols matching `want` (or all when `nil`) into `acc`, handling leaf atoms inline. */
export function xarCppCollectFormRefsIn(expr: unknown, want: unknown, acc: unknown): unknown {
  if (pairp(expr)) {
    const a = head(expr);
    if (symbolp(a)) {
      if (al_eq(a, sym("quote"))) {
        return acc;
      } else if (al_eq(a, sym("quasiquote"))) {
        if (pairp(tail(expr))) {
          return xarCppCollectQqRefsIn(head(tail(expr)), 1n, want, acc);
        } else {
          return acc;
        }
      } else {
        const s = al_str(a);
        const acc1 = ((((want === null) || want.has(s)) && (!acc.has(s))) ? mapPut(acc, s, true) : acc);
        return xarCppCollectFormRefsIn(tail(expr), want, acc1);
      }
    } else if (pairp(a)) {
      return xarCppCollectFormRefsIn(tail(expr), want, xarCppCollectFormRefsIn(a, want, acc));
    } else {
      return xarCppCollectFormRefsIn(tail(expr), want, acc);
    }
  } else if (symbolp(expr)) {
    const s = al_str(expr);
    if ((((want === null) || want.has(s)) && (!acc.has(s)))) {
      return mapPut(acc, s, true);
    } else {
      return acc;
    }
  } else {
    return acc;
  }
}

/** Single-pass symbol collector inserting every referenced symbol name in `expr` into HAMT set `acc` (O(|expr|)). */
export function xarCppCollectFormRefs(expr: unknown, acc: unknown): unknown {
  return xarCppCollectFormRefsIn(expr, null, acc);
}

/** Fused single-pass AST walk collecting both `(setq sym ...)` targets and referenced symbols in `want` (when non-nil). */
export function xarCppCollectMutsAndUsed(expr: unknown, want: unknown, muts: unknown, used: unknown): unknown {
  if (pairp(expr)) {
    const a = head(expr);
    if (symbolp(a)) {
      if (al_eq(a, sym("quote"))) {
        return [muts, used];
      } else if (al_eq(a, sym("quasiquote"))) {
        if (((!(want === null)) && pairp(tail(expr)))) {
          return [muts, xarCppCollectQqRefsIn(head(tail(expr)), 1n, want, used)];
        } else {
          return [muts, used];
        }
      } else if ((al_eq(a, sym("setq")) && pairp(tail(expr)) && symbolp(head(tail(expr))))) {
        const sv = al_str(head(tail(expr)));
        const m1 = (muts.has(sv) ? muts : mapPut(muts, sv, true));
        const u1 = (((!(want === null)) && want.has(sv) && (!used.has(sv))) ? mapPut(used, sv, true) : used);
        const u2 = (((!(want === null)) && want.has("setq") && (!u1.has("setq"))) ? mapPut(u1, "setq", true) : u1);
        return xarCppCollectMutsAndUsed(tail(tail(expr)), want, m1, u2);
      } else {
        const u1 = (
          (!(want === null))
            ? (() => {
              const s = al_str(a);
              if ((want.has(s) && (!used.has(s)))) {
                return mapPut(used, s, true);
              } else {
                return used;
              }
            })()
            : used
        );
        return xarCppCollectMutsAndUsed(tail(expr), want, muts, u1);
      }
    } else if (pairp(a)) {
      const [m1, u1] = xarCppCollectMutsAndUsed(a, want, muts, used);
      return xarCppCollectMutsAndUsed(tail(expr), want, m1, u1);
    } else {
      return xarCppCollectMutsAndUsed(tail(expr), want, muts, used);
    }
  } else if (((!(want === null)) && symbolp(expr))) {
    const s = al_str(expr);
    if ((want.has(s) && (!used.has(s)))) {
      return [muts, mapPut(used, s, true)];
    } else {
      return [muts, used];
    }
  } else {
    return [muts, used];
  }
}

/** Check whether a form is a `def`/`defun`/`def-`/`defun-local`/`defmacro` callable declaration. */
export function xarCppIsFnOrMacroP(f: unknown): unknown {
  return (
    pairp(f)
      ? (
        symbolp(head(f))
          ? (
            (xarProperListLen(f) >= 3n)
              ? al_or(
                (
                  (al_eq(head(f), sym("def")) ||
                    al_eq(head(f), sym("defun")) ||
                    al_eq(head(f), sym("def-")) ||
                    al_eq(head(f), sym("defun-local")))
                    ? xarFnHdrP(head(tail(f)))
                    : null
                ),
                () => (al_eq(head(f), sym("defmacro")) && symbolp(head(tail(f))))
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Extract the raw name and kind tag of a `def`/`defmacro` form, or `nil`. */
export function xarCppFnFormInfo(f: unknown): unknown {
  if ((!al_truthy(xarCppIsFnOrMacroP(f)))) {
    return [null, null];
  } else {
    const hn = head(f);
    if (al_eq(hn, sym("defmacro"))) {
      return [al_str(head(tail(f))), "macro"];
    } else {
      const [_fsym, fraw, _tps] = xarSplitFnHdr(head(tail(f)));
      return [fraw, ((al_eq(hn, sym("def-")) || al_eq(hn, sym("defun-local"))) ? "local" : "pub")];
    }
  }
}

/** Emit `struct Name;` forward declarations for surviving structs in `forms` right before function prototypes. */
export function xarCppCollectStructFwdsLoop(forms: unknown, idx: unknown, lastTy: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      (al_eq(head(f), sym("struct")) || al_eq(head(f), sym("defstruct"))) &&
      pairp(tail(f)) &&
      (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
      const [_ssym, snameRaw, tparams] = xarSplitTypeHdr(head(tail(f)));
      const kw = xarEnvKw(env);
      const cm = xarEnvCurmod(env);
      const cname = xarCppDeclPascal(snameRaw, cm, stbl, kw);
      if ((!(al_equal(lastTy.get(cname), idx)))) {
        return xarCppCollectStructFwdsLoop(rem, al_wrap((idx + 1n)), lastTy, env, stbl, acc);
      } else {
        const [tvars, _tpset] = xarCppDisambigTparams(tparams, kw, env, stbl, [cname]);
        const tdecl = xarCppFmtTparamsDecl(tvars, null);
        return xarCppCollectStructFwdsLoop(rem, al_wrap((idx + 1n)), lastTy, env, stbl, cons((tdecl + "struct " + cname + ";\n"), acc));
      }
    } else {
      return xarCppCollectStructFwdsLoop(rem, al_wrap((idx + 1n)), lastTy, env, stbl, acc);
    }
  }
}

/** Collect forward declarations and the set of forward-declared C++ function names in O(N). */
export function xarCppCollectFwdDeclsLoop(forms: unknown, idx: unknown, lastVal: unknown, wantFns: unknown, seenRefs: unknown, env: unknown, stbl: unknown, acc: unknown, fwdSet: unknown): unknown {
  if ((forms === null)) {
    return [((acc === null) ? "" : (bytesConcat(reverse(acc)) + "\n")), fwdSet];
  } else {
    const f = head(forms);
    const rem = tail(forms);
    const skipSeen = (
      pairp(f) &&
      (symbolp(head(f)) && (al_eq(head(f), sym("export")) || al_eq(head(f), sym("import"))))
    );
    const kw = xarEnvKw(env);
    const cm = xarEnvCurmod(env);
    const [fraw, ktag] = xarCppFnFormInfo(f);
    const cn = ((fraw === null) ? null : xarCppFnNameFor(fraw, cm, kw));
    const isSurv = ((fraw === null) ? true : al_equal(lastVal.get(cn), idx));
    const needsFwd = ((!(fraw === null)) ? (al_truthy(isSurv) ? al_bool(seenRefs.has(fraw)) : null) : null);
    const proto = (al_truthy(needsFwd) ? xarCppRenderDefunProto(f, ktag, env, stbl) : "");
    const hasP = al_bool((al_len(proto) > 0n));
    const acc2 = (al_truthy(hasP) ? cons(proto, acc) : acc);
    const fwd2 = (al_truthy(hasP) ? mapPut(fwdSet, cn, true) : fwdSet);
    const seen2 = (
      (al_truthy(skipSeen) || (!al_truthy(isSurv)))
        ? seenRefs
        : xarCppCollectFormRefsIn(f, wantFns, seenRefs)
    );
    return xarCppCollectFwdDeclsLoop(rem, al_wrap((idx + 1n)), lastVal, wantFns, seen2, env, stbl, acc2, fwd2);
  }
}

/** Render a top-level or namespace `def`/`defun`/`def-`/`defmacro` as a clean C++20 function or `inline const auto`. */
export function xarCppRenderDefunEnv(form: unknown, kindTag: unknown, env0: unknown, stbl: unknown): unknown {
  const [_fnSym, fnRaw, tparams0] = xarSplitFnHdr(head(tail(form)));
  const [tparams, evars] = xarPartitionTparams(tparams0);
  const params = head(tail(tail(form)));
  const rest = tail(tail(tail(form)));
  const kw = xarEnvKw(env0);
  const cm = xarEnvCurmod(env0);
  const fnName = xarCppFnNameFor(fnRaw, cm, kw);
  const modCtx = xarEnvToModCtx(env0);
  const fwdFns = stbl.get("__cpp_fwd_fns");
  const wasFwd = (al_bool((!(fwdFns === null))) && al_bool(fwdFns.has(fnName)));
  const [tvars, tpset] = xarCppDisambigTparams(tparams, kw, env0, stbl, null);
  const bounds = xarTparamBounds(tparams, xarHdrConstraints(head(tail(form))), null);
  const tdecl = (
    al_truthy(xarAnyBoundsP(bounds))
      ? xarCppTparamsDeclB(tvars, bounds, stbl, kw, null, null)
      : xarCppFmtTparamsDeclOpts(tvars, al_bool((!al_truthy(wasFwd))), null)
  );
  const evset = ((evars === null) ? null : xarTparamStrsToSet(evars, new Map()));
  const stblTp = xarStblWithEvset(xarStblWithTpset(stbl, tpset), evset);
  if ((!((params === null) || pairp(params) || symbolp(params)))) {
    return ("inline const auto " + fnName + " = " + xarCppRenderExpr(params, env0, stbl) + ";\n\n");
  } else {
    const [hasRet, rawRet, hasCap, capSpec, reqs0, ens0, decs, body] = xarSplitDefunPartsEv(rest, evset);
    const [retTyExpr, hasRpred, rpred] = (
  al_truthy(hasRet)
    ? xarSplitRetRefinementTp(rawRet, stblTp, tpset, modCtx)
    : [null, null, null]
);
    const [pnames, ptypes, hasRest, paramReqs, uniqPs, env1] = xarCppBindParams(params, al_equal(kindTag, "macro"), env0, stblTp);
    const isMac = al_equal(kindTag, "macro");
    const reqs = xarAppendFast(paramReqs, reqs0);
    const ens = (al_truthy(hasRpred) ? cons(rpred, ens0) : ens0);
    const wantPs = ((params === null) ? null : xarCppParamRawSet(params, isMac, new Map()));
    const [muts0, used0] = xarCppCollectMutsAndUsed(body, wantPs, new Map(), new Map());
    const muts = ((al_len(mapKeys(muts0)) === 0n) ? null : muts0);
    const stblIn = mapPut(mapPut(xarCppStblInFn(stblTp), "__cpp_muts", muts), "__cpp_cur_ret_ty", null);
    const stblFn0 = xarCppRecordParamTypes(pnames, ptypes, stblIn);
    const stblFn = xarCppRecordParamLists(pnames, params, isMac, env1, stblFn0);
    const inferredMv = (al_truthy(hasRet) ? 0n : xarCppBodyValuesArity(body));
    const multiRet = al_or(
      (al_truthy(hasRet) ? xarCppMultiRetTyP(retTyExpr) : null),
      () => al_bool((inferredMv >= 2n))
    );
    const retAnn = (al_truthy(hasRet) ? xarCppRenderRetTypeTp(retTyExpr, kw, env1, stblFn, tpset) : ((inferredMv >= 2n) ? xarCppTupleAlvalLoop(inferredMv, null) : "AlVal"));
    const retMode = ((al_equal(retAnn, "AlVal") || (al_len(retAnn) === 0n)) ? "ret" : "ret-typed");
    const stblBody = (
      al_equal(retMode, "ret-typed")
        ? mapPut(stblFn, "__cpp_cur_ret_ty", retAnn)
        : mapPut(stblFn, "__cpp_cur_ret_ty", null)
    );
    const uniqAll = (
      (al_truthy(hasRet) && al_truthy(xarTyIsUniqueP(retTyExpr)))
        ? xarAppendFast(uniqPs, [("-> " + al_str(retTyExpr))])
        : uniqPs
    );
    const capS = (al_truthy(hasCap) ? xarFmtCapSpec(capSpec) : ((!(evars === null)) ? stringJoin(evars, " ") : null));
    const kindCmt = (al_equal(kindTag, "local") ? "// local\n" : (al_truthy(isMac) ? "// macro\n" : ""));
    const capCmt = ((capS === null) ? "" : ("// effects: " + xarCppSanitizeComment(capS, null) + "\n"));
    const uniqCmt = (
      (uniqAll === null)
        ? ""
        : ("// !unique: " + xarCppSanitizeComment(stringJoin(uniqAll, ", "), null) + "\n")
    );
    const used1 = (((wantPs === null) || (reqs === null)) ? used0 : xarCppCollectFormRefsIn(reqs, wantPs, used0));
    const used2 = (((wantPs === null) || (ens === null)) ? used1 : xarCppCollectFormRefsIn(ens, wantPs, used1));
    const usedSyms = (((wantPs === null) || (decs === null)) ? used2 : xarCppCollectFormRefsIn(decs, wantPs, used2));
    const decS = xarCppRenderContractComments(decs, "decreases", env1, stblFn, null);
    const reqS = xarCppRenderContractAsserts(reqs, "requires", env1, stblFn, null);
    const pstr = xarCppFmtParamsDef(pnames, ptypes, params, hasRest, usedSyms, isMac);
    const bstr = ((ens === null) ? xarCppRenderStmts(body, retMode, 1n, env1, stblBody, multiRet, null) : (al_truthy(multiRet) ? (xarCppRenderContractComments(ens, "ensures", env1, stblFn, null) + xarCppRenderStmts(body, retMode, 1n, env1, stblBody, multiRet, null)) : (() => {
      const [resNm, envEns] = xarCppEnvAlloc(sym("result"), env1);
      const stblEns = (
        (stringp(retAnn) && (!(al_equal(retAnn, "AlVal"))))
          ? mapPut(stblFn, ("__cpp_ltype_" + resNm), retAnn)
          : stblFn
      );
      const resBind = (
        (pairp(body) && (tail(body) === null) && (!al_truthy(xarCppCompoundFormP(head(body)))))
          ? ("  const " + retAnn + " " + resNm + " = " + xarCppRenderRetExpr(head(body), env1, stblBody) + ";\n")
          : ("  const " + retAnn + " " + resNm + " = [&]() -> " + retAnn + " {\n" + xarCppRenderStmts(body, retMode, 2n, env1, stblBody, null, null) + "  }();\n")
      );
      return (resBind + xarCppRenderContractAsserts(ens, "ensures", envEns, stblEns, null) + "  return " + resNm + ";\n");
    })()));
    return (kindCmt + capCmt + uniqCmt + tdecl + "[[nodiscard]] " + retAnn + " " + fnName + "(" + pstr + ") {\n" + decS + reqS + bstr + "}\n\n");
  }
}

/** Prepare deduplicated C++20 struct field names, constructor param names, and field types (boxing recursive/incomplete types in `AlBox<T>`). */
export function xarCppPrepStructFields(fields: unknown, env: unknown, stbl: unknown, kw: unknown, tpset: unknown, boxSet: unknown, accFn: unknown, accPn: unknown, accT: unknown, seenF: unknown): unknown {
  if ((fields === null)) {
    return [reverse(accFn), reverse(accPn), reverse(accT)];
  } else {
    const [fsym, hasTy, ty] = xarSplitTypedItem(head(fields));
    const fbase = xarCppSanitizeIdent(al_str(fsym), kw);
    const fnm = (seenF.has(fbase) ? xarMangleFresh(fbase, 2n, seenF, seenF) : fbase);
    const pnm = fnm;
    const stblB = (((boxSet === null) || (stbl === null)) ? stbl : mapPut(stbl, "__cpp_box_types", boxSet));
    const fty = (al_truthy(hasTy) ? xarCppRenderTypeTp(ty, kw, env, stblB, tpset) : "AlVal");
    return xarCppPrepStructFields(tail(fields), env, stbl, kw, tpset, boxSet, cons(fnm, accFn), cons(pnm, accPn), cons(fty, accT), mapPut(seenF, fnm, true));
  }
}

/** Format C++20 struct member declarations as 2-space indented `Type field;` lines. */
export function xarCppStructFieldLines(fnames: unknown, ftypes: unknown, acc: unknown): unknown {
  if ((fnames === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xarCppStructFieldLines(tail(fnames), tail(ftypes), cons(("  " + head(ftypes) + " " + head(fnames) + ";\n"), acc));
  }
}

/** Format constructor parameter declarations as comma-separated `Type name` pairs for C++20 `make_*` helpers. */
export function xarCppCtorParams(pnames: unknown, ftypes: unknown, acc: unknown): unknown {
  if ((pnames === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    return xarCppCtorParams(tail(pnames), tail(ftypes), cons((head(ftypes) + " " + head(pnames)), acc));
  }
}

/** Format brace-initializer arguments as comma-separated `std::move(param)` items for C++20 constructors. */
export function xarCppCtorInits(pnames: unknown, acc: unknown): unknown {
  if ((pnames === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    return xarCppCtorInits(tail(pnames), cons(("std::move(" + head(pnames) + ")"), acc));
  }
}

/** Render `(struct ...)` / `(defstruct ...)` as a C++20 `struct Name { ... };` plus an inline `make_name` constructor unless user-defined. */
export function xarCppRenderDefstructEnv(form: unknown, env: unknown, stbl: unknown, fwdTypes: unknown, boxSet: unknown): unknown {
  const [_ssym, snameRaw, tparams] = xarSplitTypeHdr(head(tail(form)));
  const kw = xarEnvKw(env);
  const cm = xarEnvCurmod(env);
  const slow = stringDowncase(snameRaw);
  const cname = xarCppDeclPascal(snameRaw, cm, stbl, kw);
  const wasFwd = (al_bool((!(fwdTypes === null))) && al_bool(fwdTypes.has(slow)));
  const [tvars, tpset] = xarCppDisambigTparams(tparams, kw, env, stbl, [cname]);
  const tdecl = xarCppFmtTparamsDeclOpts(tvars, al_bool((!al_truthy(wasFwd))), null);
  const tdeclCtor = xarCppFmtTparamsDecl(tvars, null);
  const tuse = xarCppFmtTparamsUse(tvars);
  const stblTp = xarStblWithTpset(stbl, tpset);
  const fields = xarStructFieldsCtx(form, stblTp, ((tpset === null) ? new Map() : tpset), xarEnvToModCtx(env));
  const bset = mapPut(((boxSet === null) ? new Map() : boxSet), slow, true);
  const [fnames, pnames, ftypes] = xarCppPrepStructFields(fields, env, stblTp, kw, tpset, bset, null, null, null, new Map());
  const sdef = (
    (fnames === null)
      ? (tdecl + "struct " + cname + " {};\n\n")
      : (tdecl + "struct " + cname + " {\n" + xarCppStructFieldLines(fnames, ftypes, null) + "};\n\n")
  );
  const makeRaw = ("make-" + snameRaw);
  const userHasMake = al_bool((!(xarEnvRmap(env).get(makeRaw) === null)));
  const makeFn = xarCppSanitizeIdent(makeRaw, kw);
  const ctor = (
    al_truthy(userHasMake)
      ? ""
      : (tdeclCtor + "[[nodiscard]] inline " + cname + tuse + " " + makeFn + "(" + xarCppCtorParams(pnames, ftypes, null) + ") {\n" + "  return " + cname + tuse + "{" + xarCppCtorInits(pnames, null) + "};\n" + "}\n\n")
  );
  return (sdef + ctor);
}

/** Collect PascalCase names of a `data`/`deftype` ADT and all its variants for seeding template-parameter disambiguation. */
export function xarCppDataDeclNames(variants: unknown, tname: unknown, cm: unknown, stbl: unknown, kw: unknown, singleSame: unknown, acc: unknown): unknown {
  if ((variants === null)) {
    return cons(tname, acc);
  } else {
    const v = head(variants);
    const vraw = (pairp(v) ? al_str(head(v)) : al_str(v));
    const vname0 = xarCppDeclPascal(vraw, cm, stbl, kw);
    const vname = (((!al_truthy(singleSame)) && al_equal(vname0, tname)) ? (vname0 + "Variant") : vname0);
    return xarCppDataDeclNames(tail(variants), tname, cm, stbl, kw, singleSame, cons(vname, cons(vname0, acc)));
  }
}

/** Check whether a type AST expression references any type name in `tset` (for recursive or forward-referenced types). */
export function xarCppTyRefsSetP(ty: unknown, tset: unknown): unknown {
  if ((tset === null)) {
    return null;
  } else if (symbolp(ty)) {
    const [_isb, nm] = xarStripBang(stringDowncase(al_str(ty)));
    return al_bool(tset.has(nm));
  } else if ((pairp(ty) && symbolp(head(ty)))) {
    const [_isb, hn] = xarStripBang(stringDowncase(al_str(head(ty))));
    if (tset.has(hn)) {
      return true;
    } else if ((al_equal(hn, "?") || al_equal(hn, "tuple") || al_equal(hn, "pair") || al_equal(hn, "struct"))) {
      return xarCppTyListRefsSetP(tail(ty), tset);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Check whether any type expression in a list references a type in `tset`. */
export function xarCppTyListRefsSetP(tys: unknown, tset: unknown): unknown {
  if ((!pairp(tys))) {
    return null;
  } else if (al_truthy(xarCppTyRefsSetP(head(tys), tset))) {
    return true;
  } else {
    return xarCppTyListRefsSetP(tail(tys), tset);
  }
}

/** Collect into `acc` every type name from `cand-set` referenced directly (or inside `?`/`pair`/`tuple`) by `ty`. */
export function xarCppCollectTyRefs(ty: unknown, candSet: unknown, acc: unknown): unknown {
  if ((candSet === null)) {
    return acc;
  } else if (symbolp(ty)) {
    const [_isb, nm] = xarStripBang(stringDowncase(al_str(ty)));
    if (candSet.has(nm)) {
      return mapPut(acc, nm, true);
    } else {
      return acc;
    }
  } else if ((pairp(ty) && symbolp(head(ty)))) {
    const [_isb, hn] = xarStripBang(stringDowncase(al_str(head(ty))));
    const a1 = (candSet.has(hn) ? mapPut(acc, hn, true) : acc);
    return xarCppCollectTyListRefs(tail(ty), candSet, a1);
  } else {
    return acc;
  }
}

/** Collect type references across a list of type expressions. */
export function xarCppCollectTyListRefs(tys: unknown, candSet: unknown, acc: unknown): unknown {
  if ((!pairp(tys))) {
    return acc;
  } else {
    return xarCppCollectTyListRefs(tail(tys), candSet, xarCppCollectTyRefs(head(tys), candSet, acc));
  }
}

/** Collect type references from a list of struct/variant field descriptors. */
export function xarCppCollectFieldsTyRefs(fields: unknown, candSet: unknown, acc: unknown): unknown {
  if ((!pairp(fields))) {
    return acc;
  } else {
    const [_fs, hasTy, ty] = xarSplitTypedItem(head(fields));
    return xarCppCollectFieldsTyRefs(tail(fields), candSet, (al_truthy(hasTy) ? xarCppCollectTyRefs(ty, candSet, acc) : acc));
  }
}

/** Collect type references across all variants of a `(data ...)` / `(deftype ...)` form. */
export function xarCppCollectVariantsTyRefs(vs: unknown, candSet: unknown, acc: unknown): unknown {
  if ((!pairp(vs))) {
    return acc;
  } else {
    const v = head(vs);
    return xarCppCollectVariantsTyRefs(tail(vs), candSet, (pairp(v) ? xarCppCollectFieldsTyRefs(tail(v), candSet, acc) : acc));
  }
}

/** Test whether any variant field in a `(data ...)` / `(deftype ...)` form references `tlow` (self-recursive ADT). */
export function xarCppFieldsRefSelfP(fields: unknown, tlow: unknown): unknown {
  if ((!pairp(fields))) {
    return null;
  } else {
    const [_fs, hasTy, ty] = xarSplitTypedItem(head(fields));
    if ((al_truthy(hasTy) && al_truthy(xarCppTyRefsSetP(ty, mapPut(new Map(), tlow, true))))) {
      return true;
    } else {
      return xarCppFieldsRefSelfP(tail(fields), tlow);
    }
  }
}

/** Test whether any variant of an ADT is self-recursive. */
export function xarCppDataIsSelfRecP(variants: unknown, tlow: unknown): unknown {
  if ((!pairp(variants))) {
    return null;
  } else {
    const v = head(variants);
    if ((pairp(v) && al_truthy(xarCppFieldsRefSelfP(tail(v), tlow)))) {
      return true;
    } else {
      return xarCppDataIsSelfRecP(tail(variants), tlow);
    }
  }
}

/** Collect variant type expressions (`Variant` or `Variant<A>`) for `using Name = std::variant<...>;`. */
export function xarCppDataVariantTypes(variants: unknown, tname: unknown, tvars: unknown, cm: unknown, stbl: unknown, kw: unknown, singleSame: unknown, acc: unknown): unknown {
  if ((variants === null)) {
    return reverse(acc);
  } else {
    const v = head(variants);
    const vraw = (pairp(v) ? al_str(head(v)) : al_str(v));
    const vname0 = xarCppDeclPascal(vraw, cm, stbl, kw);
    const vname = (((!al_truthy(singleSame)) && al_equal(vname0, tname)) ? (vname0 + "Variant") : vname0);
    const tuse = xarCppFmtTparamsUse(tvars);
    return xarCppDataVariantTypes(tail(variants), tname, tvars, cm, stbl, kw, singleSame, cons((vname + tuse), acc));
  }
}

/** Emit forward `struct Variant;` declarations (with `= AlVal` defaults on first decl) for recursive or forward-referenced C++20 ADTs. */
export function xarCppRenderDataFwdDecls(variants: unknown, tname: unknown, tvars: unknown, cm: unknown, stbl: unknown, kw: unknown, singleSame: unknown, acc: unknown): unknown {
  if ((variants === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const v = head(variants);
    const vraw = (pairp(v) ? al_str(head(v)) : al_str(v));
    const vname0 = xarCppDeclPascal(vraw, cm, stbl, kw);
    const vname = (((!al_truthy(singleSame)) && al_equal(vname0, tname)) ? (vname0 + "Variant") : vname0);
    const tdecl = xarCppFmtTparamsDeclOpts(tvars, true, null);
    return xarCppRenderDataFwdDecls(tail(variants), tname, tvars, cm, stbl, kw, singleSame, cons((tdecl + "struct " + vname + ";\n"), acc));
  }
}

/** Render each `(data ...)` / `(deftype ...)` ADT variant as a C++20 `struct` definition. */
export function xarCppRenderDataVariants(variants: unknown, env: unknown, tname: unknown, tvars: unknown, tpset: unknown, stbl: unknown, kw: unknown, singleSame: unknown, withDefs: unknown, boxSet: unknown, acc: unknown): unknown {
  if ((variants === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const v = head(variants);
    const vraw = (pairp(v) ? al_str(head(v)) : al_str(v));
    const vname0 = xarCppDeclPascal(vraw, xarEnvCurmod(env), stbl, kw);
    const vname = (((!al_truthy(singleSame)) && al_equal(vname0, tname)) ? (vname0 + "Variant") : vname0);
    const fields = (pairp(v) ? tail(v) : null);
    const tdecl = xarCppFmtTparamsDeclOpts(tvars, withDefs, null);
    const [fnames, _pnames, ftypes] = xarCppPrepStructFields(fields, env, stbl, kw, tpset, boxSet, null, null, null, new Map());
    const vdef = (
      (fnames === null)
        ? (tdecl + "struct " + vname + " {};\n\n")
        : (tdecl + "struct " + vname + " {\n" + xarCppStructFieldLines(fnames, ftypes, null) + "};\n\n")
    );
    return xarCppRenderDataVariants(tail(variants), env, tname, tvars, tpset, stbl, kw, singleSame, withDefs, boxSet, cons(vdef, acc));
  }
}

/** Render an algebraic `(data ...)` / `(deftype ...)` type as variant structs + `using Name = std::variant<...>;` (or `std::monostate` when empty). */
export function xarCppRenderDataEnv(form: unknown, env: unknown, stbl: unknown, fwdTypes: unknown, boxSet: unknown): unknown {
  const [_tsym, tnameRaw, tparams] = xarSplitTypeHdr(head(tail(form)));
  const kw = xarEnvKw(env);
  const cm = xarEnvCurmod(env);
  const tlow = stringDowncase(tnameRaw);
  const tname = xarCppDeclPascal(tnameRaw, cm, stbl, kw);
  const vs = tail(tail(form));
  const singleSame = (
    pairp(vs)
      ? (
        (tail(vs) === null)
          ? (() => {
            const v0 = head(vs);
            const vraw = (pairp(v0) ? al_str(head(v0)) : al_str(v0));
            return al_equal(xarCppDeclPascal(vraw, cm, stbl, kw), tname);
          })()
          : null
      )
      : null
  );
  const declNames = xarCppDataDeclNames(vs, tname, cm, stbl, kw, singleSame, null);
  const wasFwd = (al_bool((!(fwdTypes === null))) && al_bool(fwdTypes.has(tlow)));
  const [tvars, tpset] = xarCppDisambigTparams(tparams, kw, env, stbl, declNames);
  const stblTp = xarStblWithTpset(stbl, tpset);
  const tdeclDef = xarCppFmtTparamsDeclOpts(tvars, true, null);
  const isRec = ((!al_truthy(singleSame)) ? ((!(vs === null)) ? xarCppDataIsSelfRecP(vs, tlow) : null) : null);
  const vtypes = xarCppDataVariantTypes(vs, tname, tvars, cm, stbl, kw, singleSame, null);
  const bset = mapPut(((boxSet === null) ? new Map() : boxSet), tlow, true);
  const aliasDef = (al_truthy(singleSame) ? "" : ((vtypes === null) ? (tdeclDef + "using " + tname + " = std::monostate;\n\n") : (tdeclDef + "using " + tname + " = std::variant<" + stringJoin(vtypes, ", ") + ">;\n\n")));
  if (al_truthy(wasFwd)) {
    return xarCppRenderDataVariants(vs, env, tname, tvars, tpset, stblTp, kw, singleSame, null, bset, null);
  } else if (al_truthy(isRec)) {
    return (xarCppRenderDataFwdDecls(vs, tname, tvars, cm, stbl, kw, singleSame, null) + aliasDef + xarCppRenderDataVariants(vs, env, tname, tvars, tpset, stblTp, kw, singleSame, null, bset, null));
  } else {
    return (xarCppRenderDataVariants(vs, env, tname, tvars, tpset, stblTp, kw, singleSame, true, bset, null) + aliasDef);
  }
}

/** Render a `(type Alias Target)` or generic `(type (Alias tp1 ...) Target)` declaration as a C++20 `using` alias. */
export function xarCppRenderTypeAliasEnv(form: unknown, env: unknown, stbl: unknown): unknown {
  const [_tsym, tnameRaw, tparams] = xarSplitTypeHdr(head(tail(form)));
  const kw = xarEnvKw(env);
  const cname = xarCppDeclPascal(tnameRaw, xarEnvCurmod(env), stbl, kw);
  const [tvars, tpset] = xarCppDisambigTparams(tparams, kw, env, stbl, [cname]);
  const tdecl = xarCppFmtTparamsDeclOpts(tvars, true, null);
  const stblTp = xarStblWithTpset(stbl, tpset);
  const rhs = xarCppRenderTypeTp(head(tail(tail(form))), kw, env, stblTp, tpset);
  return (tdecl + "using " + cname + " = " + rhs + ";\n\n");
}

/** Render `(import ...)` forms as clean C++20 `// using ...` / `// namespace ...` comments. */
export function xarCppRenderImport(args: unknown, kw: unknown): unknown {
  if (((args === null) || (!symbolp(head(args))))) {
    return "";
  } else {
    const mraw = al_str(head(args));
    const ns = xarCppFmtModPath(mraw, kw);
    const [hasAl, alias, hasOn, onlys] = xarParseImportOpts(tail(args), null, null, null, null);
    if ((al_truthy(hasOn) && al_truthy(xarProperListP(onlys)))) {
      return ("// using " + xarCppSanitizeComment((ns + "::{" + stringJoin(xarExportNames(onlys, null), ", ") + "}"), null) + "\n");
    } else if (al_truthy(hasAl)) {
      return ("// namespace " + xarCppSanitizeComment((xarCppSanitizeIdent(al_str(alias), kw) + " = " + ns), null) + "  (import " + xarCppSanitizeComment(mraw, null) + ")\n");
    } else {
      return ("// using namespace " + xarCppSanitizeComment(ns, null) + "  (import " + xarCppSanitizeComment(mraw, null) + ")\n");
    }
  }
}

/** Compute last-definition indices for value/type deduplication plus the set of raw value names defined in this scope. */
export function xarCppScopeLastDefs(forms: unknown, idx: unknown, env: unknown, stbl: unknown, lastVal: unknown, lastTy: unknown, allTys: unknown, rawVals: unknown): unknown {
  if ((forms === null)) {
    return [lastVal, lastTy, allTys, rawVals];
  } else {
    const f = head(forms);
    const rem = tail(forms);
    const kw = xarEnvKw(env);
    const cm = xarEnvCurmod(env);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarCppScopeLastDefs(rem, al_wrap((idx + 1n)), env, stbl, lastVal, lastTy, allTys, rawVals);
    } else {
      const hn = al_str(head(f));
      const flen = xarProperListLen(f);
      if (al_truthy(xarCppIsFnOrMacroP(f))) {
        const [fraw, _kt] = xarCppFnFormInfo(f);
        const cn = xarCppFnNameFor(fraw, cm, kw);
        return xarCppScopeLastDefs(rem, al_wrap((idx + 1n)), env, stbl, mapPut(lastVal, cn, idx), lastTy, allTys, mapPut(rawVals, fraw, true));
      } else if ((al_equal(hn, "defvar") && (flen >= 2n) && symbolp(head(tail(f))))) {
        const raw = al_str(head(tail(f)));
        const vn = xarCppSanitizeIdent(raw, kw);
        return xarCppScopeLastDefs(rem, al_wrap((idx + 1n)), env, stbl, mapPut(lastVal, vn, idx), lastTy, allTys, mapPut(rawVals, raw, true));
      } else if (((al_truthy(xarStrEq2(hn, "struct", "defstruct")) ||
          al_truthy(xarStrEq2(hn, "data", "deftype")) ||
          al_equal(hn, "type")) &&
        (flen >= 2n) &&
        (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
        const [_ts, traw, _tps] = xarSplitTypeHdr(head(tail(f)));
        const cn = xarCppDeclPascal(traw, cm, stbl, kw);
        const tlow = stringDowncase(traw);
        return xarCppScopeLastDefs(rem, al_wrap((idx + 1n)), env, stbl, lastVal, mapPut(lastTy, cn, idx), (al_equal(hn, "type") ? allTys : mapPut(allTys, tlow, true)), rawVals);
      } else {
        return xarCppScopeLastDefs(rem, al_wrap((idx + 1n)), env, stbl, lastVal, lastTy, allTys, rawVals);
      }
    }
  }
}

/** Collect raw names of functions, macros, and `defvar`s directly defined inside a module body. */
export function xarCppModLocalVals(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if (al_truthy(xarCppIsFnOrMacroP(f))) {
      const [fraw, _kt] = xarCppFnFormInfo(f);
      return xarCppModLocalVals(rem, mapPut(acc, fraw, true));
    } else if ((pairp(f) &&
      symbolp(head(f)) &&
      al_eq(head(f), sym("defvar")) &&
      pairp(tail(f)) &&
      symbolp(head(tail(f))))) {
      return xarCppModLocalVals(rem, mapPut(acc, al_str(head(tail(f))), true));
    } else {
      return xarCppModLocalVals(rem, acc);
    }
  }
}

/** Check whether an expression references any symbol in `outer-vals` that is not shadowed by `local-vals`. */
export function xarCppExprRefsOuterP(expr: unknown, outerVals: unknown, localVals: unknown): unknown {
  if (symbolp(expr)) {
    const s = al_str(expr);
    return (al_bool(outerVals.has(s)) && al_bool((!localVals.has(s))));
  } else if ((!pairp(expr))) {
    return null;
  } else if ((symbolp(head(expr)) &&
    (al_eq(head(expr), sym("quote")) || al_eq(head(expr), sym("quasiquote"))))) {
    return null;
  } else {
    return al_or(
      xarCppExprRefsOuterP(head(expr), outerVals, localVals),
      () => xarCppExprRefsOuterP(tail(expr), outerVals, localVals)
    );
  }
}

/** Check whether an inline `(module ...)` body references any enclosing-scope `def`/`defmacro`/`defvar`. */
export function xarCppModRefsOuterP(modBody: unknown, rawVals: unknown): unknown {
  if ((al_len(mapKeys(rawVals)) === 0n)) {
    return null;
  } else {
    const lvals = xarCppModLocalVals(modBody, new Map());
    return xarCppExprRefsOuterP(modBody, rawVals, lvals);
  }
}

/** Test whether a top-level/module form is a type declaration (`struct`/`defstruct`/`data`/`deftype`/`type`). */
export function xarCppTypeDeclFormP(f: unknown): unknown {
  return (
    pairp(f)
      ? (
        symbolp(head(f))
          ? (() => {
            const hn = al_str(head(f));
            const flen = xarProperListLen(f);
            return al_or(
              (
                al_truthy(al_or(xarStrEq2(hn, "struct", "defstruct"), () => xarStrEq2(hn, "data", "deftype")))
                  ? (
                    al_bool((flen >= 2n)) &&
                    (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))
                  )
                  : null
              ),
              () => (
                al_equal(hn, "type") &&
                (
                  al_bool((flen >= 3n)) &&
                  (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))
                )
              )
            );
          })()
          : null
      )
      : null
  );
}

/** Identify sibling `struct`/`data` types referenced before their definition so they get forward declarations and `AlBox<T>` boxing. */
export function xarCppFindFwdTypes(forms: unknown, idx: unknown, lastTy: unknown, allTys: unknown, defined: unknown, env: unknown, stbl: unknown, needFwd: unknown): unknown {
  if ((forms === null)) {
    return needFwd;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    const kw = xarEnvKw(env);
    const cm = xarEnvCurmod(env);
    if ((!al_truthy(xarCppTypeDeclFormP(f)))) {
      return xarCppFindFwdTypes(rem, al_wrap((idx + 1n)), lastTy, allTys, defined, env, stbl, needFwd);
    } else {
      const hn = al_str(head(f));
      const [_ts, traw, _tps] = xarSplitTypeHdr(head(tail(f)));
      const cn = xarCppDeclPascal(traw, cm, stbl, kw);
      const tlow = stringDowncase(traw);
      if ((!(al_equal(lastTy.get(cn), idx)))) {
        return xarCppFindFwdTypes(rem, al_wrap((idx + 1n)), lastTy, allTys, defined, env, stbl, needFwd);
      } else {
        const refs = (al_truthy(xarStrEq2(hn, "struct", "defstruct")) ? (() => {
          const fields = xarStructFieldsCtx(f, stbl, new Map(), xarEnvToModCtx(env));
          return xarCppCollectFieldsTyRefs(fields, allTys, new Map());
        })() : (al_truthy(xarStrEq2(hn, "data", "deftype")) ? xarCppCollectVariantsTyRefs(tail(tail(f)), allTys, new Map()) : (al_equal(hn, "type") ? xarCppCollectTyRefs(head(tail(tail(f))), allTys, new Map()) : new Map())));
        const nf2 = xarCppMarkUndefRefs(mapKeys(refs), defined, tlow, needFwd);
        return xarCppFindFwdTypes(rem, al_wrap((idx + 1n)), lastTy, allTys, mapPut(defined, tlow, true), env, stbl, nf2);
      }
    }
  }
}

/** Add any referenced type in `ks` that is neither already defined nor equal to `self-low` into `need-fwd`. */
export function xarCppMarkUndefRefs(ks: unknown, defined: unknown, selfLow: unknown, needFwd: unknown): unknown {
  if ((ks === null)) {
    return needFwd;
  } else {
    const k = head(ks);
    return xarCppMarkUndefRefs(tail(ks), defined, selfLow, ((al_equal(k, selfLow) || defined.has(k)) ? needFwd : mapPut(needFwd, k, true)));
  }
}

/** Emit forward declarations (`struct B;` or variant structs + `using B = std::variant<...>;`) for sibling types referenced before definition. */
export function xarCppEmitFwdTypesLoop(forms: unknown, idx: unknown, lastTy: unknown, needFwd: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    if ((acc === null)) {
      return "";
    } else {
      return (bytesConcat(reverse(acc)) + "\n");
    }
  } else {
    const f = head(forms);
    const rem = tail(forms);
    const kw = xarEnvKw(env);
    const cm = xarEnvCurmod(env);
    if ((!al_truthy(xarCppTypeDeclFormP(f)))) {
      return xarCppEmitFwdTypesLoop(rem, al_wrap((idx + 1n)), lastTy, needFwd, env, stbl, acc);
    } else {
      const hn = al_str(head(f));
      const [_ts, traw, tparams] = xarSplitTypeHdr(head(tail(f)));
      const cn = xarCppDeclPascal(traw, cm, stbl, kw);
      const tlow = stringDowncase(traw);
      if (((!(al_equal(lastTy.get(cn), idx))) || (!needFwd.has(tlow)))) {
        return xarCppEmitFwdTypesLoop(rem, al_wrap((idx + 1n)), lastTy, needFwd, env, stbl, acc);
      } else if (al_truthy(xarStrEq2(hn, "struct", "defstruct"))) {
        const [tvars, _tpset] = xarCppDisambigTparams(tparams, kw, env, stbl, [cn]);
        const tdecl = xarCppFmtTparamsDeclOpts(tvars, true, null);
        return xarCppEmitFwdTypesLoop(rem, al_wrap((idx + 1n)), lastTy, needFwd, env, stbl, cons((tdecl + "struct " + cn + ";\n"), acc));
      } else if (al_truthy(xarStrEq2(hn, "data", "deftype"))) {
        const vs = tail(tail(f));
        const singleSame = (
          pairp(vs)
            ? (
              (tail(vs) === null)
                ? (() => {
                  const v0 = head(vs);
                  const vraw = (pairp(v0) ? al_str(head(v0)) : al_str(v0));
                  return al_equal(xarCppDeclPascal(vraw, cm, stbl, kw), cn);
                })()
                : null
            )
            : null
        );
        const declNames = xarCppDataDeclNames(vs, cn, cm, stbl, kw, singleSame, null);
        const [tvars, _tpset] = xarCppDisambigTparams(tparams, kw, env, stbl, declNames);
        const tdecl = xarCppFmtTparamsDeclOpts(tvars, true, null);
        const vtypes = xarCppDataVariantTypes(vs, cn, tvars, cm, stbl, kw, singleSame, null);
        const vfwds = xarCppRenderDataFwdDecls(vs, cn, tvars, cm, stbl, kw, singleSame, null);
        const alias = (al_truthy(singleSame) ? "" : ((vtypes === null) ? (tdecl + "using " + cn + " = std::monostate;\n") : (tdecl + "using " + cn + " = std::variant<" + stringJoin(vtypes, ", ") + ">;\n")));
        return xarCppEmitFwdTypesLoop(rem, al_wrap((idx + 1n)), lastTy, needFwd, env, stbl, cons((vfwds + alias), acc));
      } else {
        return xarCppEmitFwdTypesLoop(rem, al_wrap((idx + 1n)), lastTy, needFwd, env, stbl, acc);
      }
    }
  }
}

/** Partition `forms` into Pass 1 (exports, imports, types, and modules in source order) and Pass 2 (`def`/`defmacro`/`defvar`/split module values/exprs). */
export function xarCppPartitionScope(forms: unknown, idx: unknown, rawVals: unknown, p1: unknown, p2: unknown, splitMods: unknown): unknown {
  if ((forms === null)) {
    return [reverse(p1), reverse(p2), splitMods];
  } else {
    const f = head(forms);
    const rem = tail(forms);
    const isPair = (pairp(f) && symbolp(head(f)));
    const hn = (al_truthy(isPair) ? al_str(head(f)) : "");
    const flen = (al_truthy(isPair) ? xarProperListLen(f) : 0n);
    const isMod = (
      al_truthy(isPair)
        ? (al_equal(hn, "module") && (al_bool((flen >= 2n)) && symbolp(head(tail(f)))))
        : null
    );
    if (al_truthy(isMod)) {
      if (al_truthy(xarCppModRefsOuterP(tail(tail(f)), rawVals))) {
        return xarCppPartitionScope(rem, al_wrap((idx + 1n)), rawVals, cons(cons(idx, f), p1), cons(cons(idx, f), p2), mapPut(splitMods, idx, true));
      } else {
        return xarCppPartitionScope(rem, al_wrap((idx + 1n)), rawVals, cons(cons(idx, f), p1), p2, splitMods);
      }
    } else if ((al_truthy(xarCppTypeDeclFormP(f)) ||
      al_truthy(xarTraitFormP(f)) ||
      (al_truthy(isPair) &&
        (al_equal(hn, "import") ||
          al_equal(hn, "export") ||
          al_equal(hn, "extern-c") ||
          al_equal(hn, "export-c"))))) {
      return xarCppPartitionScope(rem, al_wrap((idx + 1n)), rawVals, cons(cons(idx, f), p1), p2, splitMods);
    } else {
      return xarCppPartitionScope(rem, al_wrap((idx + 1n)), rawVals, p1, cons(cons(idx, f), p2), splitMods);
    }
  }
}

/** Build the set of `all-tys` minus `defined` (i.e. types in this scope not yet defined at the current Pass-1 point). */
export function xarCppDiffSets(ks: unknown, defined: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    return xarCppDiffSets(tail(ks), defined, (defined.has(k) ? acc : mapPut(acc, k, true)));
  }
}

/** Render the Pass 1 (type/import/export) half of a split `(module ...)` and return saved state for its Pass 2 half. */
export function xarCppRenderModuleP1(form: unknown, env: unknown, stbl: unknown, annotate: unknown, docmap: unknown, docPfx: unknown): unknown {
  const mname = al_str(head(tail(form)));
  const mlow = stringDowncase(mname);
  const kw = xarEnvKw(env);
  const ns = xarCppFmtModPath(mname, kw);
  const body = tail(tail(form));
  const menv0 = xarEnvWithMod(xarEnvWithUsed(xarCppEnvEmpty(stbl), xarEnvUsed(env)), mlow, new Map(), new Map());
  const menv = xarCppEnvSeedTopDefs(body, menv0);
  const [lastVal, lastTy, allTys, rawVals] = xarCppScopeLastDefs(body, 0n, menv, stbl, new Map(), new Map(), new Map(), new Map());
  const [mp1, mp2, msplit] = xarCppPartitionScope(body, 0n, rawVals, null, null, new Map());
  const needFwd = xarCppFindFwdTypes(body, 0n, lastTy, allTys, new Map(), menv, stbl, new Map());
  const typeFwds = xarCppEmitFwdTypesLoop(body, 0n, lastTy, needFwd, menv, stbl, null);
  const [menv1, mp1Str, msplitSt] = xarCppRenderPass1(mp1, lastTy, allTys, needFwd, new Map(), msplit, new Map(), stbl, annotate, menv, docmap, docPfx, null);
  const p1Inner = (typeFwds + mp1Str);
  const p1Code = (
    (al_len(p1Inner) === 0n)
      ? ""
      : ("namespace " + ns + " {\n\n" + p1Inner + "}  // namespace " + ns + "\n\n")
  );
  const state = [ns, body, menv1, lastVal, mp2, msplit, msplitSt, docPfx, al_bool((al_len(p1Code) > 0n))];
  return [p1Code, state];
}

/** Render Pass 1 forms (exports, imports, types, and modules in source order) before function forward decls. */
export function xarCppRenderPass1(items: unknown, lastTy: unknown, allTys: unknown, fwdTypes: unknown, defined: unknown, splitMods: unknown, splitStates: unknown, stbl: unknown, annotate: unknown, env: unknown, docmap: unknown, docPfx: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return [env, bytesConcat(reverse(acc)), splitStates];
  } else {
    const item = head(items);
    const idx = head(item);
    const f = tail(item);
    const rem = tail(items);
    const hn = ((pairp(f) && symbolp(head(f))) ? al_str(head(f)) : "");
    const kw = xarEnvKw(env);
    const cm = xarEnvCurmod(env);
    if (al_equal(hn, "import")) {
      const env2 = xarCppEnvApplyImport(env, f, stbl);
      const code = xarCppRenderImport(tail(f), kw);
      const nextIsImp = (
        pairp(rem) &&
        (
          pairp(tail(head(rem))) &&
          (symbolp(head(tail(head(rem)))) && al_equal(al_str(head(tail(head(rem)))), "import"))
        )
      );
      const code2 = (((!al_truthy(nextIsImp)) && (al_len(code) > 0n)) ? (code + "\n") : code);
      const ann = (al_truthy(annotate) ? xarCppAnnotateLine(f) : "");
      return xarCppRenderPass1(rem, lastTy, allTys, fwdTypes, defined, splitMods, splitStates, stbl, annotate, env2, docmap, docPfx, cons(code2, cons(ann, acc)));
    } else if (al_equal(hn, "export")) {
      const code = ("// export: " + xarCppSanitizeComment(stringJoin(xarExportNames(tail(f), null), ", "), null) + "\n\n");
      const ann = (al_truthy(annotate) ? xarCppAnnotateLine(f) : "");
      return xarCppRenderPass1(rem, lastTy, allTys, fwdTypes, defined, splitMods, splitStates, stbl, annotate, env, docmap, docPfx, cons(code, cons(ann, acc)));
    } else if (al_equal(hn, "extern-c")) {
      const code = xarRenderExternC(f, env, "cpp");
      const ann = (al_truthy(annotate) ? xarCppAnnotateLine(f) : "");
      return xarCppRenderPass1(rem, lastTy, allTys, fwdTypes, defined, splitMods, splitStates, stbl, annotate, env, docmap, docPfx, cons(code, cons(ann, acc)));
    } else if (al_equal(hn, "export-c")) {
      const code = xarRenderExportC(f, env, "cpp");
      const ann = (al_truthy(annotate) ? xarCppAnnotateLine(f) : "");
      return xarCppRenderPass1(rem, lastTy, allTys, fwdTypes, defined, splitMods, splitStates, stbl, annotate, env, docmap, docPfx, cons(code, cons(ann, acc)));
    } else if (al_truthy(xarTraitFormP(f))) {
      const code = xarCppRenderTraitEnv(f, env, stbl);
      const ann = (al_truthy(annotate) ? xarCppAnnotateLine(f) : "");
      const doc = xarCppRenderDocblockFor(f, docmap, docPfx, idx);
      return xarCppRenderPass1(rem, lastTy, allTys, fwdTypes, defined, splitMods, splitStates, stbl, annotate, env, docmap, docPfx, cons(code, cons(doc, cons(ann, acc))));
    } else if (al_equal(hn, "module")) {
      const cpfx = (al_equal(docPfx, "t:") ? ("m:" + al_str(idx) + ":") : "");
      if (splitMods.has(idx)) {
        const [p1Code, mstate] = xarCppRenderModuleP1(f, env, stbl, annotate, docmap, cpfx);
        const ann = ((al_truthy(annotate) && (al_len(p1Code) > 0n)) ? xarCppAnnotateLine(f) : "");
        const doc = ((al_len(p1Code) > 0n) ? xarCppRenderDocblockFor(f, docmap, docPfx, idx) : "");
        const acc2 = ((al_len(p1Code) > 0n) ? cons(p1Code, cons(doc, cons(ann, acc))) : acc);
        return xarCppRenderPass1(rem, lastTy, allTys, fwdTypes, defined, splitMods, mapPut(splitStates, idx, mstate), stbl, annotate, env, docmap, docPfx, acc2);
      } else {
        const code = xarCppRenderModuleEnv(f, env, stbl, annotate, docmap, cpfx);
        const ann = (al_truthy(annotate) ? xarCppAnnotateLine(f) : "");
        const doc = xarCppRenderDocblockFor(f, docmap, docPfx, idx);
        return xarCppRenderPass1(rem, lastTy, allTys, fwdTypes, defined, splitMods, splitStates, stbl, annotate, env, docmap, docPfx, cons(code, cons(doc, cons(ann, acc))));
      }
    } else {
      const [_ts, traw, _tps] = xarSplitTypeHdr(head(tail(f)));
      const cn = xarCppDeclPascal(traw, cm, stbl, kw);
      const tlow = stringDowncase(traw);
      if ((!(al_equal(lastTy.get(cn), idx)))) {
        return xarCppRenderPass1(rem, lastTy, allTys, fwdTypes, defined, splitMods, splitStates, stbl, annotate, env, docmap, docPfx, acc);
      } else {
        const undefSet = xarCppDiffSets(mapKeys(allTys), defined, new Map());
        const code = (al_truthy(xarStrEq2(hn, "struct", "defstruct")) ? xarCppRenderDefstructEnv(f, env, stbl, fwdTypes, undefSet) : (al_truthy(xarStrEq2(hn, "data", "deftype")) ? xarCppRenderDataEnv(f, env, stbl, fwdTypes, undefSet) : xarCppRenderTypeAliasEnv(f, env, stbl)));
        const ann = (al_truthy(annotate) ? xarCppAnnotateLine(f) : "");
        const doc = xarCppRenderDocblockFor(f, docmap, docPfx, idx);
        return xarCppRenderPass1(rem, lastTy, allTys, fwdTypes, mapPut(defined, tlow, true), splitMods, splitStates, stbl, annotate, env, docmap, docPfx, cons(code, cons(doc, cons(ann, acc))));
      }
    }
  }
}

/** Add both bare symbol and trailing `/member` suffix into `acc` so cross-module references match split-module forward decls. */
export function xarCppAddMemberRefs(ks: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const s = head(ks);
    const sl = xarLastSlashLoop(s, 0n, al_len(s), -1n);
    const a1 = mapPut(acc, s, true);
    const a2 = (
      ((sl > 0n) && (al_wrap((sl + 1n)) < al_len(s)))
        ? mapPut(a1, al_sub(s, al_wrap((sl + 1n)), al_len(s)), true)
        : a1
    );
    return xarCppAddMemberRefs(tail(ks), a2);
  }
}

/** Collect prototypes for functions inside a split module referenced by any earlier form in the enclosing scope. */
export function xarCppCollectModNeededProtos(body: unknown, idx: unknown, lastVal: unknown, wantRefs: unknown, menv: unknown, stbl: unknown, acc: unknown): unknown {
  if ((body === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const f = head(body);
    const kw = xarEnvKw(menv);
    const cm = xarEnvCurmod(menv);
    const [fraw, ktag] = xarCppFnFormInfo(f);
    const isSurv = (al_bool((!(fraw === null))) && al_equal(lastVal.get(xarCppFnNameFor(fraw, cm, kw)), idx));
    const proto = ((al_truthy(isSurv) && wantRefs.has(fraw)) ? xarCppRenderDefunProto(f, ktag, menv, stbl) : "");
    const acc2 = ((al_len(proto) > 0n) ? cons(proto, acc) : acc);
    return xarCppCollectModNeededProtos(tail(body), al_wrap((idx + 1n)), lastVal, wantRefs, menv, stbl, acc2);
  }
}

/** Emit `namespace M { protos... }` forward decls for split modules whose functions are referenced by earlier enclosing forms. */
export function xarCppEmitSplitModFwds(forms: unknown, idx: unknown, splitMods: unknown, splitStates: unknown, seenRefs: unknown, stbl: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if (splitMods.has(idx)) {
      const st = splitStates.get(idx);
      const ns = al_at(st, 0n);
      const body = al_at(st, 1n);
      const menv1 = al_at(st, 2n);
      const mlastVal = al_at(st, 3n);
      const want = xarCppAddMemberRefs(mapKeys(seenRefs), new Map());
      const protos = xarCppCollectModNeededProtos(body, 0n, mlastVal, want, menv1, stbl, null);
      const blk = (
        (al_len(protos) === 0n)
          ? ""
          : ("namespace " + ns + " {\n" + protos + "}  // namespace " + ns + "\n\n")
      );
      const seen2 = xarCppCollectFormRefs(f, seenRefs);
      return xarCppEmitSplitModFwds(rem, al_wrap((idx + 1n)), splitMods, splitStates, seen2, stbl, ((al_len(blk) > 0n) ? cons(blk, acc) : acc));
    } else {
      const skip = (
        pairp(f) &&
        (symbolp(head(f)) && (al_eq(head(f), sym("export")) || al_eq(head(f), sym("import"))))
      );
      const seen2 = (al_truthy(skip) ? seenRefs : xarCppCollectFormRefs(f, seenRefs));
      return xarCppEmitSplitModFwds(rem, al_wrap((idx + 1n)), splitMods, splitStates, seen2, stbl, acc);
    }
  }
}

/** Render the Pass 2 (value definitions, internal forward decls, and init blocks) half of a split `(module ...)`. */
export function xarCppRenderModuleP2(mstate: unknown, stbl: unknown, annotate: unknown, docmap: unknown): unknown {
  const ns = al_at(mstate, 0n);
  const body = al_at(mstate, 1n);
  const menv1 = al_at(mstate, 2n);
  const mlastVal = al_at(mstate, 3n);
  const mp2 = al_at(mstate, 4n);
  const msplit = al_at(mstate, 5n);
  const msplitSt = al_at(mstate, 6n);
  const cpfx = al_at(mstate, 7n);
  const [mfnFwds, mfwdSet] = xarCppCollectFwdDeclsLoop(body, 0n, mlastVal, null, new Map(), menv1, stbl, null, new Map());
  const msplitFwds = (
    (al_len(mapKeys(msplit)) === 0n)
      ? ""
      : xarCppEmitSplitModFwds(body, 0n, msplit, msplitSt, new Map(), stbl, null)
  );
  const mp2Str = xarCppRenderPass2(mp2, mlastVal, msplitSt, mapPut(stbl, "__cpp_fwd_fns", mfwdSet), annotate, menv1, docmap, cpfx, null);
  const inner = (mfnFwds + msplitFwds + mp2Str);
  if ((al_len(inner) === 0n)) {
    return "";
  } else {
    return ("namespace " + ns + " {\n\n" + inner + "}  // namespace " + ns + "\n\n");
  }
}

/** Render Pass 2 forms (`def`/`defmacro`/`defvar`/split module values/top-level exprs) skipping shadowed redefinitions. */
export function xarCppRenderPass2(items: unknown, lastVal: unknown, splitStates: unknown, stbl: unknown, annotate: unknown, env: unknown, docmap: unknown, docPfx: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const item = head(items);
    const idx = head(item);
    const f = tail(item);
    const rem = tail(items);
    const kw = xarEnvKw(env);
    const cm = xarEnvCurmod(env);
    if (al_truthy(xarImplFormP(f))) {
      const code = xarCppRenderImplEnv(f, env, stbl);
      const ann = (al_truthy(annotate) ? xarCppAnnotateLine(f) : "");
      const doc = xarCppRenderDocblockFor(f, docmap, docPfx, idx);
      return xarCppRenderPass2(rem, lastVal, splitStates, stbl, annotate, env, docmap, docPfx, cons(code, cons(doc, cons(ann, acc))));
    } else if (al_truthy(xarCppIsFnOrMacroP(f))) {
      const [fraw, ktag] = xarCppFnFormInfo(f);
      const cn = xarCppFnNameFor(fraw, cm, kw);
      if ((!(al_equal(lastVal.get(cn), idx)))) {
        return xarCppRenderPass2(rem, lastVal, splitStates, stbl, annotate, env, docmap, docPfx, acc);
      } else {
        const code = xarCppRenderDefunEnv(f, ktag, env, stbl);
        const ann = (al_truthy(annotate) ? xarCppAnnotateLine(f) : "");
        const doc = xarCppRenderDocblockFor(f, docmap, docPfx, idx);
        return xarCppRenderPass2(rem, lastVal, splitStates, stbl, annotate, env, docmap, docPfx, cons(code, cons(doc, cons(ann, acc))));
      }
    } else if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(al_str(head(f)), "defvar") &&
      (xarProperListLen(f) >= 2n) &&
      symbolp(head(tail(f))))) {
      const vn = xarCppSanitizeIdent(al_str(head(tail(f))), kw);
      if ((!(al_equal(lastVal.get(vn), idx)))) {
        return xarCppRenderPass2(rem, lastVal, splitStates, stbl, annotate, env, docmap, docPfx, acc);
      } else {
        const vval = ((xarProperListLen(f) >= 3n) ? xarCppRenderExpr(head(tail(tail(f))), env, stbl) : "nullptr");
        const ann = (al_truthy(annotate) ? xarCppAnnotateLine(f) : "");
        const doc = xarCppRenderDocblockFor(f, docmap, docPfx, idx);
        return xarCppRenderPass2(rem, lastVal, splitStates, stbl, annotate, env, docmap, docPfx, cons(("inline auto " + vn + " = " + vval + ";\n\n"), cons(doc, cons(ann, acc))));
      }
    } else if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(al_str(head(f)), "module") &&
      (xarProperListLen(f) >= 2n) &&
      symbolp(head(tail(f))))) {
      const mstate = ((splitStates === null) ? null : splitStates.get(idx));
      if ((!(mstate === null))) {
        const code = xarCppRenderModuleP2(mstate, stbl, annotate, docmap);
        const hadP1 = al_at(mstate, 8n);
        const ann = (
          (al_truthy(annotate) && (!al_truthy(hadP1)) && (al_len(code) > 0n))
            ? xarCppAnnotateLine(f)
            : ""
        );
        const doc = (
          ((!al_truthy(hadP1)) && (al_len(code) > 0n))
            ? xarCppRenderDocblockFor(f, docmap, docPfx, idx)
            : ""
        );
        const acc2 = ((al_len(code) > 0n) ? cons(code, cons(doc, cons(ann, acc))) : acc);
        return xarCppRenderPass2(rem, lastVal, splitStates, stbl, annotate, env, docmap, docPfx, acc2);
      } else {
        const cpfx = (al_equal(docPfx, "t:") ? ("m:" + al_str(idx) + ":") : "");
        const code = xarCppRenderModuleEnv(f, env, stbl, annotate, docmap, cpfx);
        const ann = (al_truthy(annotate) ? xarCppAnnotateLine(f) : "");
        const doc = xarCppRenderDocblockFor(f, docmap, docPfx, idx);
        return xarCppRenderPass2(rem, lastVal, splitStates, stbl, annotate, env, docmap, docPfx, cons(code, cons(doc, cons(ann, acc))));
      }
    } else {
      const muts0 = xarCppCollectMuts(f, new Map());
      const muts = ((al_len(mapKeys(muts0)) === 0n) ? null : muts0);
      const stblIn = mapPut(xarCppStblInFn(stbl), "__cpp_muts", muts);
      const code = ("[[maybe_unused]] static const int xar_init_" + al_str(idx) + " = []() -> int {\n" + xarCppRenderStmts([f], "void", 1n, env, stblIn, null, null) + "  return 0;\n}();\n\n");
      const ann = (al_truthy(annotate) ? xarCppAnnotateLine(f) : "");
      return xarCppRenderPass2(rem, lastVal, splitStates, stbl, annotate, env, docmap, docPfx, cons(code, cons(ann, acc)));
    }
  }
}

/** Render a full C++20 scope (top-level or namespace): type forward decls -> Pass 1 types/imports/modules -> O(N) struct/fn/macro/split-mod forward decls -> Pass 2 defs/inits. */
export function xarCppRenderScope(forms: unknown, env: unknown, stbl: unknown, annotate: unknown, docmap: unknown, docPfx: unknown): unknown {
  const [lastVal, lastTy, allTys, rawVals] = xarCppScopeLastDefs(forms, 0n, env, stbl, new Map(), new Map(), new Map(), new Map());
  const [p1, p2, splitMods] = xarCppPartitionScope(forms, 0n, rawVals, null, null, new Map());
  const needFwd = xarCppFindFwdTypes(forms, 0n, lastTy, allTys, new Map(), env, stbl, new Map());
  const typeFwds = xarCppEmitFwdTypesLoop(forms, 0n, lastTy, needFwd, env, stbl, null);
  const [env1, p1Str, splitStates] = xarCppRenderPass1(p1, lastTy, allTys, needFwd, new Map(), splitMods, new Map(), stbl, annotate, env, docmap, docPfx, null);
  const [fnFwds0, fwdSet] = xarCppCollectFwdDeclsLoop(forms, 0n, lastVal, rawVals, new Map(), env1, stbl, null, new Map());
  const fnFwds = (
    (al_len(fnFwds0) === 0n)
      ? ""
      : (xarCppCollectStructFwdsLoop(forms, 0n, lastTy, env1, stbl, null) + fnFwds0)
  );
  const splitFwds = (
    (al_len(mapKeys(splitMods)) === 0n)
      ? ""
      : xarCppEmitSplitModFwds(forms, 0n, splitMods, splitStates, new Map(), stbl, null)
  );
  const p2Str = xarCppRenderPass2(p2, lastVal, splitStates, mapPut(stbl, "__cpp_fwd_fns", fwdSet), annotate, env1, docmap, docPfx, null);
  return (typeFwds + p1Str + fnFwds + splitFwds + p2Str);
}

/** Render a `(module ...)` block as a C++20 `namespace mod::path { ... }  // namespace mod::path` block. */
export function xarCppRenderModuleEnv(form: unknown, env: unknown, stbl: unknown, annotate: unknown, docmap: unknown, docPfx: unknown): unknown {
  const mname = al_str(head(tail(form)));
  const mlow = stringDowncase(mname);
  const kw = xarEnvKw(env);
  const ns = xarCppFmtModPath(mname, kw);
  const body = tail(tail(form));
  const menv0 = xarEnvWithMod(xarEnvWithUsed(xarCppEnvEmpty(stbl), xarEnvUsed(env)), mlow, new Map(), new Map());
  const menv = xarCppEnvSeedTopDefs(body, menv0);
  const bstr = xarCppRenderScope(body, menv, stbl, annotate, docmap, docPfx);
  return ("namespace " + ns + " {\n\n" + bstr + "}  // namespace " + ns + "\n\n");
}

/** Emit lightweight C++20 definitions only for the `Al*` types and `sexp`/`al_*` helpers referenced in the rendered body. */
export function xarCppPreludeCode(used: unknown): unknown {
  return ((
    (used.has("AlSym") || used.has("al_sym"))
      ? ("struct AlSym {\n" + "  std::string name;\n" + "  bool operator==(const AlSym&) const = default;\n" + "};\n" + "template <> struct std::hash<AlSym> {\n" + "  std::size_t operator()(const AlSym& s) const noexcept { return std::hash<std::string>{}(s.name); }\n" + "};\n\n")
      : ""
  ) + (
    used.has("AlPid")
      ? ("template <typename M = void>\n" + "struct AlPid {\n" + "  int64_t id{};\n" + "  AlPid() = default;\n" + "  AlPid(int64_t v) : id(v) {}\n" + "  template <typename U, std::enable_if_t<!std::is_same_v<U, M> && (std::is_void_v<U> || std::is_void_v<M>), int> = 0>\n" + "  AlPid(const AlPid<U>& o) : id(o.id) {}\n" + "  operator int64_t() const { return id; }\n" + "  bool operator==(const AlPid&) const = default;\n" + "};\n\n")
      : ""
  ) + (
    (used.has("AlBox") || used.has("al_unbox"))
      ? ("template <typename T, typename U> struct al_box_accepts : std::is_same<T, U> {};\n" + "template <typename... Alts, typename U>\n" + "struct al_box_accepts<std::variant<Alts...>, U>\n" + "  : std::bool_constant<std::is_same_v<std::variant<Alts...>, U> || (std::is_same_v<Alts, U> || ...)> {};\n" + "template <typename T> struct AlBox {\n" + "  std::shared_ptr<T> ptr;\n" + "  AlBox() = default;\n" + "  AlBox(std::nullptr_t) : ptr(nullptr) {}\n" + "  AlBox(std::shared_ptr<T> p) : ptr(std::move(p)) {}\n" + "  template <typename U, std::enable_if_t<al_box_accepts<T, std::decay_t<U>>::value, int> = 0>\n" + "  AlBox(U&& v) : ptr(std::make_shared<T>(std::forward<U>(v))) {}\n" + "  const T& operator*() const { return *ptr; }\n" + "  T& operator*() { return *ptr; }\n" + "  const T* operator->() const { return ptr.get(); }\n" + "  T* operator->() { return ptr.get(); }\n" + "  explicit operator bool() const { return ptr != nullptr; }\n" + "  bool is_null() const { return ptr == nullptr; }\n" + "  operator const T&() const { return *ptr; }\n" + "};\n\n")
      : ""
  ) + (
    used.has("AlVal")
      ? ("struct AlVal {\n" + "  enum class Kind : uint8_t { Nil, Bool, Int, F64, Str, Sym, Other } kind = Kind::Nil;\n" + "  int64_t iv = 0;\n" + "  double fv = 0.0;\n" + "  std::string sv{};\n" + "  AlVal() = default;\n" + "  AlVal(std::nullptr_t) : kind(Kind::Nil) {}\n" + "  AlVal(bool b) : kind(b ? Kind::Bool : Kind::Nil), iv(b ? 1 : 0) {}\n" + "  template <typename T, std::enable_if_t<std::is_integral_v<std::decay_t<T>> && !std::is_same_v<std::decay_t<T>, bool>, int> = 0>\n" + "  AlVal(T x) : kind(Kind::Int), iv(static_cast<int64_t>(x)) {}\n" + "  template <typename T, std::enable_if_t<std::is_floating_point_v<std::decay_t<T>>, int> = 0>\n" + "  AlVal(T x) : kind(Kind::F64), fv(static_cast<double>(x)) {}\n" + "  AlVal(std::string s) : kind(Kind::Str), sv(std::move(s)) {}\n" + "  AlVal(const char* s) : kind(s ? Kind::Str : Kind::Nil), sv(s ? s : \"\") {}\n" + "  AlVal(const AlVal&) = default;\n" + "  AlVal(AlVal&&) = default;\n" + "  AlVal& operator=(const AlVal&) = default;\n" + "  AlVal& operator=(AlVal&&) = default;\n" + "  template <typename T, std::enable_if_t<\n" + "    !std::is_same_v<std::decay_t<T>, AlVal> &&\n" + "    !std::is_same_v<std::decay_t<T>, std::nullptr_t> &&\n" + "    !std::is_same_v<std::decay_t<T>, bool> &&\n" + "    !std::is_integral_v<std::decay_t<T>> &&\n" + "    !std::is_floating_point_v<std::decay_t<T>> &&\n" + "    !std::is_same_v<std::decay_t<T>, std::string> &&\n" + "    !std::is_same_v<std::decay_t<T>, const char*> &&\n" + "    !std::is_same_v<std::decay_t<T>, char*>, int> = 0>\n" + "  AlVal(T&& x) : kind(Kind::Other) {\n" + "    if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) {\n" + "      kind = Kind::Sym; sv = x.name;\n" + "    } else if constexpr (requires { x.has_value(); *x; }) {\n" + "      if (x.has_value()) *this = AlVal(*x);\n" + "      else kind = Kind::Nil;\n" + "    } else { (void)x; }\n" + "  }\n" + "  bool is_null() const { return kind == Kind::Nil; }\n" + "  bool is_int() const { return kind == Kind::Int; }\n" + "  bool is_f64() const { return kind == Kind::F64; }\n" + "  bool is_str() const { return kind == Kind::Str; }\n" + "  bool is_sym() const { return kind == Kind::Sym; }\n" + "  explicit operator bool() const { return !is_null(); }\n" + "  operator int64_t() const { return kind == Kind::Int ? iv : (kind == Kind::F64 ? static_cast<int64_t>(fv) : 0); }\n" + "  explicit operator double() const { return kind == Kind::F64 ? fv : (kind == Kind::Int ? static_cast<double>(iv) : 0.0); }\n" + "  operator std::string() const { return sv; }\n" + (
        (used.has("AlSym") || used.has("al_sym"))
          ? "  operator AlSym() const { return AlSym{sv}; }\n"
          : ""
      ) + "  template <typename T> operator std::vector<T>() const { return {}; }\n" + "  template <typename K, typename V> operator std::unordered_map<K, V>() const { return {}; }\n" + "  template <typename A, typename B> operator std::pair<A, B>() const { return {}; }\n" + "  template <typename... Ts> operator std::tuple<Ts...>() const { return {}; }\n" + "  template <typename T> const T* try_as() const { return nullptr; }\n" + "  template <typename... Args> AlVal operator()(Args&&...) const { return {}; }\n" + "  AlVal operator-() const {\n" + "    if (kind == Kind::Int) return AlVal(static_cast<int64_t>(0ULL - static_cast<uint64_t>(iv)));\n" + "    if (kind == Kind::F64) return AlVal(-fv);\n" + "    return {};\n" + "  }\n" + "  AlVal operator~() const { return kind == Kind::Int ? AlVal(~iv) : AlVal{}; }\n" + "  bool operator!() const { return is_null(); }\n" + "  template <typename T> static constexpr bool is_mix_v = std::is_arithmetic_v<std::decay_t<T>> || std::is_same_v<std::decay_t<T>, std::nullptr_t> || std::is_same_v<std::decay_t<T>, std::string> || std::is_same_v<std::decay_t<T>, const char*>;\n" + "  template <typename A, typename B> static constexpr bool is_mixed_pair_v = (std::is_same_v<std::decay_t<A>, AlVal> && is_mix_v<B>) || (is_mix_v<A> && std::is_same_v<std::decay_t<B>, AlVal>);\n" + "  friend AlVal operator+(const AlVal& a, const AlVal& b) {\n" + "    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) + static_cast<uint64_t>(b.iv)));\n" + "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv + b.fv);\n" + "    return {};\n" + "  }\n" + "  friend AlVal operator-(const AlVal& a, const AlVal& b) {\n" + "    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) - static_cast<uint64_t>(b.iv)));\n" + "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv - b.fv);\n" + "    return {};\n" + "  }\n" + "  friend AlVal operator*(const AlVal& a, const AlVal& b) {\n" + "    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) * static_cast<uint64_t>(b.iv)));\n" + "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv * b.fv);\n" + "    return {};\n" + "  }\n" + "  friend AlVal operator/(const AlVal& a, const AlVal& b) {\n" + "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv / b.fv);\n" + "    return {};\n" + "  }\n" + "  friend AlVal operator%(const AlVal&, const AlVal&) { return {}; }\n" + "  friend AlVal operator<<(const AlVal&, const AlVal&) { return {}; }\n" + "  friend AlVal operator>>(const AlVal&, const AlVal&) { return {}; }\n" + "  friend AlVal operator&(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv & b.iv) : AlVal{}; }\n" + "  friend AlVal operator|(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv | b.iv) : AlVal{}; }\n" + "  friend AlVal operator^(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv ^ b.iv) : AlVal{}; }\n" + "  friend bool operator==(const AlVal& a, const AlVal& b) {\n" + "    if (a.kind != b.kind) return false;\n" + "    switch (a.kind) {\n" + "      case Kind::Nil: return true;\n" + "      case Kind::Bool:\n" + "      case Kind::Int: return a.iv == b.iv;\n" + "      case Kind::F64: return a.fv == b.fv;\n" + "      case Kind::Str:\n" + "      case Kind::Sym: return a.sv == b.sv;\n" + "      default: return false;\n" + "    }\n" + "  }\n" + "  friend bool operator<(const AlVal& a, const AlVal& b) {\n" + "    if (a.kind == Kind::Int && b.kind == Kind::Int) return a.iv < b.iv;\n" + "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return a.fv < b.fv;\n" + "    return false;\n" + "  }\n" + "  friend bool operator<=(const AlVal& a, const AlVal& b) {\n" + "    if (a.kind == Kind::Int && b.kind == Kind::Int) return a.iv <= b.iv;\n" + "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return a.fv <= b.fv;\n" + "    return false;\n" + "  }\n" + "  friend bool operator>(const AlVal& a, const AlVal& b) { return b < a; }\n" + "  friend bool operator>=(const AlVal& a, const AlVal& b) { return b <= a; }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator+(const A& a, const B& b) { return AlVal(a) + AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator-(const A& a, const B& b) { return AlVal(a) - AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator*(const A& a, const B& b) { return AlVal(a) * AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator/(const A& a, const B& b) { return AlVal(a) / AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator%(const A& a, const B& b) { return AlVal(a) % AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator&(const A& a, const B& b) { return AlVal(a) & AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator|(const A& a, const B& b) { return AlVal(a) | AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator^(const A& a, const B& b) { return AlVal(a) ^ AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<std::is_same_v<std::decay_t<A>, AlVal> && is_mix_v<B>, int> = 0> friend bool operator==(const A& a, const B& b) { return a == AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator<(const A& a, const B& b) { return AlVal(a) < AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator<=(const A& a, const B& b) { return AlVal(a) <= AlVal(b); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator>(const A& a, const B& b) { return AlVal(b) < AlVal(a); }\n" + "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator>=(const A& a, const B& b) { return AlVal(b) <= AlVal(a); }\n" + "};\n" + "template <> struct std::hash<AlVal> {\n" + "  std::size_t operator()(const AlVal& v) const noexcept {\n" + "    return std::hash<int64_t>{}(v.iv) ^ std::hash<std::string>{}(v.sv);\n" + "  }\n" + "};\n\n")
      : ""
  ) + (
    used.has("AlPair")
      ? ("struct AlPair {\n" + "  AlVal head;\n" + "  AlVal tail;\n" + "  template <typename A, typename B>\n" + "  operator std::pair<A, B>() const { return {static_cast<A>(head), static_cast<B>(tail)}; }\n" + "};\n\n")
      : ""
  ) + (used.has("AlMap") ? "using AlMap = std::unordered_map<AlVal, AlVal>;\n\n" : "") + (
    used.has("al_sym")
      ? "inline AlSym al_sym(std::string s) { return AlSym{std::move(s)}; }\n"
      : ""
  ) + (
    used.has("sexp")
      ? "template <typename... Args> inline AlVal sexp(Args&&...) { return {}; }\n"
      : ""
  ) + (
    used.has("al_list")
      ? "template <typename... Args> inline AlVal al_list(Args&&...) { return {}; }\n"
      : ""
  ) + (
    used.has("al_is_null")
      ? ("template <typename T> inline bool al_is_null(const T& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (std::is_same_v<D, std::nullptr_t>) { (void)x; return true; }\n" + "  else if constexpr (std::is_same_v<D, bool>) return !x;\n" + "  else if constexpr (requires { x.is_null(); }) return x.is_null();\n" + "  else if constexpr (requires { x.has_value(); *x; }) return !x.has_value() || al_is_null(*x);\n" + "  else if constexpr (requires { x.has_value(); }) return !x.has_value();\n" + "  else if constexpr (std::is_pointer_v<std::remove_cv_t<std::remove_reference_t<T>>>) return x == nullptr;\n" + "  else { (void)x; return false; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_list_empty")
      ? ("template <typename T> inline bool al_list_empty(const T& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (requires { x.has_value(); *x; }) return !x.has_value() || al_list_empty(*x);\n" + "  else if constexpr (!std::is_same_v<D, std::string> &&\n" + "                     requires { typename D::value_type; x.empty(); std::declval<D&>().push_back(std::declval<typename D::value_type>()); }) return x.empty();\n" + "  else return al_is_null(x);\n" + "}\n")
      : ""
  ) + (
    used.has("al_truthy")
      ? "template <typename T> inline bool al_truthy(const T& x) { return !al_is_null(x); }\n"
      : ""
  ) + (
    used.has("al_narrow")
      ? ("template <typename R, typename T> inline R al_narrow(T&& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (std::is_same_v<D, R>) return static_cast<T&&>(x);\n" + "  else if constexpr (std::is_same_v<D, std::nullptr_t>) { (void)x; return R{}; }\n" + "  else if constexpr (requires { typename R::value_type; std::declval<const R&>().has_value(); *std::declval<const R&>(); }) {\n" + "    if constexpr (requires { x.is_null(); }) return x.is_null() ? R{} : R(al_narrow<typename R::value_type>(static_cast<T&&>(x)));\n" + "    else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? R(al_narrow<typename R::value_type>(*x)) : R{};\n" + "    else return R(al_narrow<typename R::value_type>(static_cast<T&&>(x)));\n" + "  } else if constexpr (requires { R(static_cast<T&&>(x)); }) return R(static_cast<T&&>(x));\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_narrow<R>(*x) : R{};\n" + "  else if constexpr (!std::is_pointer_v<D> && requires { static_cast<bool>(x); *x; }) return static_cast<bool>(x) ? al_narrow<R>(*x) : R{};\n" + "  else if constexpr (!std::is_same_v<R, std::string> && !std::is_same_v<D, std::string> &&\n" + "                     requires { typename R::value_type; std::declval<R&>().push_back(std::declval<typename R::value_type>()); } &&\n" + "                     requires { x.begin(); x.end(); x.size(); }) {\n" + "    R out;\n" + "    if constexpr (requires { out.reserve(x.size()); }) out.reserve(x.size());\n" + "    for (const auto& e : x) out.push_back(al_narrow<typename R::value_type>(e));\n" + "    return out;\n" + "  } else { (void)x; return R{}; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_and")
      ? "template <typename A, typename F> inline AlVal al_and(const A& a, F&& b) { return al_truthy(a) ? AlVal(b()) : AlVal(nullptr); }\n"
      : ""
  ) + (
    used.has("al_or")
      ? "template <typename A, typename F> inline AlVal al_or(const A& a, F&& b) { return al_truthy(a) ? AlVal(a) : AlVal(b()); }\n"
      : ""
  ) + (
    used.has("al_if")
      ? ("template <typename F1, typename F2> inline auto al_if(bool c, F1&& a, F2&& b) {\n" + "  using R1 = std::decay_t<std::invoke_result_t<F1>>;\n" + "  using R2 = std::decay_t<std::invoke_result_t<F2>>;\n" + "  if constexpr (std::is_same_v<R1, R2>) {\n" + "    return c ? a() : b();\n" + "  } else if constexpr ((std::is_same_v<R1, std::string> && !std::is_same_v<R2, std::nullptr_t> && std::is_convertible_v<R2, std::string_view>) ||\n" + "                       (std::is_same_v<R2, std::string> && !std::is_same_v<R1, std::nullptr_t> && std::is_convertible_v<R1, std::string_view>)) {\n" + "    return c ? std::string(a()) : std::string(b());\n" + "  } else if constexpr (std::is_integral_v<R1> && !std::is_same_v<R1, bool> &&\n" + "                       std::is_integral_v<R2> && !std::is_same_v<R2, bool>) {\n" + "    return c ? static_cast<int64_t>(a()) : static_cast<int64_t>(b());\n" + "  } else {\n" + "    return c ? AlVal(a()) : AlVal(b());\n" + "  }\n" + "}\n")
      : ""
  ) + (
    used.has("al_first_val")
      ? ("template <typename T> struct al_is_tuple : std::false_type {};\n" + "template <typename... Ts> struct al_is_tuple<std::tuple<Ts...>> : std::true_type {};\n" + "template <typename T> inline auto al_first_val(T&& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (al_is_tuple<D>::value) {\n" + "    if constexpr (std::tuple_size_v<D> > 0) return std::get<0>(std::forward<T>(x));\n" + "    else return nullptr;\n" + "  } else {\n" + "    return std::forward<T>(x);\n" + "  }\n" + "}\n")
      : ""
  ) + (
    used.has("al_unbox")
      ? ("template <typename T> inline const T& al_unbox(const T& x) { return x; }\n" + "template <typename... Alts> inline const std::variant<Alts...>& al_unbox(const AlBox<std::variant<Alts...>>& x) { return *x.ptr; }\n")
      : ""
  ) + (
    (used.has("al_shl") ||
      used.has("al_shr") ||
      used.has("al_fx_add") ||
      used.has("al_fx_sub") ||
      used.has("al_fx_mul") ||
      used.has("al_fx_div") ||
      used.has("al_fx_neg"))
      ? "inline int64_t al_fx_wrap(uint64_t u) { return static_cast<int64_t>(u << 3) >> 3; }\n"
      : ""
  ) + (
    (used.has("al_div") || used.has("al_fx_div"))
      ? ("template <typename A, typename B> inline auto al_div(const A& a, const B& b) {\n" + "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" + "  if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) {\n" + "    return static_cast<double>(a) / static_cast<double>(b);\n" + "  } else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" + "    const int64_t x = static_cast<int64_t>(a), y = static_cast<int64_t>(b);\n" + "    if (y == 0) throw std::runtime_error(\"division by zero\");\n" + "    if (x == (-9223372036854775807LL - 1) && y == -1) return static_cast<int64_t>(-9223372036854775807LL - 1);\n" + "    const int64_t q = x / y, r = x % y;\n" + "    return (r != 0 && ((x < 0) != (y < 0))) ? (q - 1) : q;\n" + "  } else { (void)a; (void)b; return AlVal{}; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_fx_div")
      ? ("template <typename A, typename B> inline auto al_fx_div(const A& a, const B& b) {\n" + "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" + "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" + "    return al_fx_wrap(static_cast<uint64_t>(al_div(a, b)));\n" + "  } else { return al_div(a, b); }\n" + "}\n")
      : ""
  ) + (
    used.has("al_mod")
      ? ("template <typename A, typename B> inline auto al_mod(const A& a, const B& b) {\n" + "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" + "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" + "    const int64_t x = static_cast<int64_t>(a), y = static_cast<int64_t>(b);\n" + "    if (y == 0) throw std::runtime_error(\"modulo by zero\");\n" + "    if (x == (-9223372036854775807LL - 1) && y == -1) return int64_t{0};\n" + "    const int64_t m = x % y;\n" + "    return (m != 0 && ((m < 0) != (y < 0))) ? (m + y) : m;\n" + "  } else { (void)a; (void)b; return AlVal{}; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_shl")
      ? ("template <typename A, typename B> inline auto al_shl(const A& a, const B& b) {\n" + "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" + "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" + "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) << (static_cast<uint64_t>(static_cast<int64_t>(b)) & 63ULL));\n" + "  } else { (void)a; (void)b; return AlVal{}; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_shr")
      ? ("template <typename A, typename B> inline auto al_shr(const A& a, const B& b) {\n" + "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" + "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" + "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a))) >> (static_cast<uint64_t>(static_cast<int64_t>(b)) & 63ULL);\n" + "  } else { (void)a; (void)b; return AlVal{}; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_fx_add")
      ? ("template <typename A, typename B> inline auto al_fx_add(const A& a, const B& b) {\n" + "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" + "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" + "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) + static_cast<uint64_t>(static_cast<int64_t>(b)));\n" + "  } else { return AlVal(a) + AlVal(b); }\n" + "}\n")
      : ""
  ) + (
    used.has("al_fx_sub")
      ? ("template <typename A, typename B> inline auto al_fx_sub(const A& a, const B& b) {\n" + "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" + "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" + "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) - static_cast<uint64_t>(static_cast<int64_t>(b)));\n" + "  } else { return AlVal(a) - AlVal(b); }\n" + "}\n")
      : ""
  ) + (
    used.has("al_fx_mul")
      ? ("template <typename A, typename B> inline auto al_fx_mul(const A& a, const B& b) {\n" + "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" + "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" + "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) * static_cast<uint64_t>(static_cast<int64_t>(b)));\n" + "  } else { return AlVal(a) * AlVal(b); }\n" + "}\n")
      : ""
  ) + (
    used.has("al_fx_neg")
      ? ("template <typename A> inline auto al_fx_neg(const A& a) {\n" + "  using DA = std::decay_t<A>;\n" + "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool>) {\n" + "    return al_fx_wrap(0ULL - static_cast<uint64_t>(static_cast<int64_t>(a)));\n" + "  } else if constexpr (std::is_floating_point_v<DA>) {\n" + "    return -static_cast<double>(a);\n" + "  } else { return -AlVal(a); }\n" + "}\n")
      : ""
  ) + (
    used.has("al_neg")
      ? ("template <typename A> inline auto al_neg(const A& a) {\n" + "  using DA = std::decay_t<A>;\n" + "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool>) {\n" + "    return static_cast<int64_t>(0ULL - static_cast<uint64_t>(static_cast<int64_t>(a)));\n" + "  } else if constexpr (std::is_floating_point_v<DA>) {\n" + "    return -static_cast<double>(a);\n" + "  } else { return -AlVal(a); }\n" + "}\n")
      : ""
  ) + (
    used.has("al_eq")
      ? ("template <typename A, typename B> inline bool al_eq(const A& a, const B& b) {\n" + "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" + "  if constexpr (std::is_same_v<DA, std::nullptr_t> && std::is_same_v<DB, std::nullptr_t>) { (void)a; (void)b; return true; }\n" + "  else if constexpr (std::is_same_v<DA, std::nullptr_t> || std::is_same_v<DB, std::nullptr_t>) {\n" + "    if constexpr (std::is_same_v<DA, bool>) { (void)b; return !a; }\n" + "    else if constexpr (std::is_same_v<DB, bool>) { (void)a; return !b; }\n" + "    else if constexpr (requires { a.is_null(); }) { (void)b; return a.is_null(); }\n" + "    else if constexpr (requires { b.is_null(); }) { (void)a; return b.is_null(); }\n" + "    else if constexpr (requires { a.has_value(); }) { (void)b; return !a.has_value(); }\n" + "    else if constexpr (requires { b.has_value(); }) { (void)a; return !b.has_value(); }\n" + "    else { (void)a; (void)b; return false; }\n" + "  } else if constexpr (std::is_same_v<DA, bool> && std::is_same_v<DB, bool>) return a == b;\n" + "  else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) return static_cast<int64_t>(a) == static_cast<int64_t>(b);\n" + "  else if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) return static_cast<double>(a) == static_cast<double>(b);\n" + "  else if constexpr (std::is_convertible_v<DA, std::string_view> && std::is_convertible_v<DB, std::string_view>) return std::string_view(a) == std::string_view(b);\n" + "  else if constexpr (std::is_same_v<DA, DB> && requires { a == b; }) return a == b;\n" + "  else if constexpr (std::is_same_v<DA, AlVal> || std::is_same_v<DB, AlVal>) return AlVal(a) == AlVal(b);\n" + "  else { (void)a; (void)b; return false; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_equal")
      ? ("template <typename A, typename B> inline bool al_equal(const A& a, const B& b) {\n" + "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" + "  if constexpr (std::is_same_v<DA, std::nullptr_t> && std::is_same_v<DB, std::nullptr_t>) { (void)a; (void)b; return true; }\n" + "  else if constexpr (std::is_same_v<DA, std::nullptr_t> || std::is_same_v<DB, std::nullptr_t>) {\n" + "    if constexpr (std::is_same_v<DA, bool>) { (void)b; return !a; }\n" + "    else if constexpr (std::is_same_v<DB, bool>) { (void)a; return !b; }\n" + "    else if constexpr (requires { a.is_null(); }) { (void)b; return a.is_null(); }\n" + "    else if constexpr (requires { b.is_null(); }) { (void)a; return b.is_null(); }\n" + "    else if constexpr (requires { a.has_value(); }) { (void)b; return !a.has_value(); }\n" + "    else if constexpr (requires { b.has_value(); }) { (void)a; return !b.has_value(); }\n" + "    else { (void)a; (void)b; return false; }\n" + "  } else if constexpr (std::is_same_v<DA, bool> && std::is_same_v<DB, bool>) return a == b;\n" + "  else if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) {\n" + "    const double x = static_cast<double>(a), y = static_cast<double>(b);\n" + "    return ((x != x) && (y != y)) || x == y;\n" + "  } else if constexpr (std::is_convertible_v<DA, std::string_view> && std::is_convertible_v<DB, std::string_view>) {\n" + "    return std::string_view(a) == std::string_view(b);\n" + "  } else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) return static_cast<int64_t>(a) == static_cast<int64_t>(b);\n" + "  else if constexpr (std::is_same_v<DA, DB> && requires { a == b; }) return a == b;\n" + "  else if constexpr (std::is_same_v<DA, AlVal> || std::is_same_v<DB, AlVal>) return AlVal(a) == AlVal(b);\n" + "  else { (void)a; (void)b; return false; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_cons")
      ? ("template <typename H, typename T> inline auto al_cons(H&& h, const T& t) {\n" + "  using DT = std::decay_t<T>;\n" + "  if constexpr (requires { t.begin(); t.end(); t.size(); typename DT::value_type; requires !std::is_same_v<DT, std::string>; }) {\n" + "    using E = typename DT::value_type;\n" + "    if constexpr (std::is_constructible_v<E, H>) {\n" + "      DT r; r.reserve(t.size() + 1); r.push_back(E(std::forward<H>(h))); r.insert(r.end(), t.begin(), t.end()); return r;\n" + "    } else if constexpr (requires { h.has_value(); *h; requires std::is_constructible_v<E, decltype(*h)>; }) {\n" + "      DT r; r.reserve(t.size() + 1); r.push_back(h.has_value() ? E(*h) : E{}); r.insert(r.end(), t.begin(), t.end()); return r;\n" + "    } else { return AlPair{AlVal(std::forward<H>(h)), AlVal(t)}; }\n" + "  } else { return AlPair{AlVal(std::forward<H>(h)), AlVal(t)}; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_head")
      ? ("template <typename C> inline auto al_head(const C& xs) {\n" + "  using D = std::decay_t<C>;\n" + "  if constexpr (requires { xs.first; xs.second; }) return xs.first;\n" + "  else if constexpr (requires { xs.head; }) return xs.head;\n" + "  else if constexpr (requires { xs.front(); xs.empty(); } && !std::is_same_v<D, std::string>) return xs.empty() ? typename D::value_type{} : static_cast<typename D::value_type>(xs.front());\n" + "  else { (void)xs; return AlVal{}; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_tail")
      ? ("template <typename C> inline auto al_tail(const C& xs) {\n" + "  using D = std::decay_t<C>;\n" + "  if constexpr (requires { xs.first; xs.second; }) return xs.second;\n" + "  else if constexpr (requires { xs.tail; }) return xs.tail;\n" + "  else if constexpr (requires { xs.begin(); xs.end(); xs.empty(); } && !std::is_same_v<D, std::string>) {\n" + "    if (xs.empty()) return D{};\n" + "    auto it = xs.begin(); ++it;\n" + "    return D(it, xs.end());\n" + "  } else { (void)xs; return AlVal{}; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_list_head_or")
      ? ("template <typename C, typename D> inline auto al_list_head_or(const C& xs, const D& d) {\n" + "  using DC = std::decay_t<C>;\n" + "  if constexpr (requires { xs.front(); xs.empty(); } && !std::is_same_v<DC, std::string>) {\n" + "    using E = typename DC::value_type;\n" + "    return xs.empty() ? static_cast<E>(d) : xs.front();\n" + "  } else { (void)xs; return AlVal(d); }\n" + "}\n")
      : ""
  ) + (
    used.has("al_is_pair")
      ? ("template <typename T> inline bool al_is_pair(const T& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (requires { x.head; x.tail; } || requires { x.first; x.second; }) { (void)x; return true; }\n" + "  else if constexpr (requires { x.empty(); } && !std::is_same_v<D, std::string>) return !x.empty();\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_pair(*x);\n" + "  else { (void)x; return false; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_is_vec")
      ? ("template <typename T> inline bool al_is_vec(const T& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (requires { x.size(); x.data(); } && !std::is_same_v<D, std::string>) { (void)x; return true; }\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_vec(*x);\n" + "  else { (void)x; return false; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_is_sym")
      ? ("template <typename T> inline bool al_is_sym(const T& x) {\n" + "  if constexpr (requires { x.is_sym(); }) return x.is_sym();\n" + "  else if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) { (void)x; return true; }\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_sym(*x);\n" + "  else { (void)x; return false; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_is_str")
      ? ("template <typename T> inline bool al_is_str(const T& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, const char*> || std::is_same_v<D, std::string_view>) { (void)x; return true; }\n" + "  else if constexpr (requires { x.is_str(); }) return x.is_str();\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_str(*x);\n" + "  else { (void)x; return false; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_is_int")
      ? ("template <typename T> inline bool al_is_int(const T& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) { (void)x; return true; }\n" + "  else if constexpr (requires { x.is_int(); }) return x.is_int();\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_int(*x);\n" + "  else { (void)x; return false; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_is_f64")
      ? ("template <typename T> inline bool al_is_f64(const T& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (std::is_floating_point_v<D>) { (void)x; return true; }\n" + "  else if constexpr (requires { x.is_f64(); }) return x.is_f64();\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_f64(*x);\n" + "  else { (void)x; return false; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_is_map")
      ? ("template <typename T> inline bool al_is_map(const T& x) {\n" + "  if constexpr (requires { typename std::decay_t<T>::mapped_type; }) { (void)x; return true; }\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_map(*x);\n" + "  else { (void)x; return false; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_is_list")
      ? "template <typename T> inline bool al_is_list(const T& x) { return al_is_null(x) || al_is_pair(x); }\n"
      : ""
  ) + (
    used.has("al_is_future")
      ? "template <typename T> inline bool al_is_future(const T&) { return false; }\n"
      : ""
  ) + (
    used.has("al_is_pid")
      ? "template <typename T> inline bool al_is_pid(const T& x) { return al_is_int(x); }\n"
      : ""
  ) + (
    used.has("al_is_fn")
      ? "template <typename T> inline bool al_is_fn(const T&) { return false; }\n"
      : ""
  ) + (
    used.has("al_int")
      ? ("template <typename T> inline int64_t al_int(const T& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) return static_cast<int64_t>(x);\n" + "  else if constexpr (std::is_floating_point_v<D>) return static_cast<int64_t>(x);\n" + "  else if constexpr (std::is_same_v<D, AlVal>) return static_cast<int64_t>(x);\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_int(*x) : 0;\n" + "  else { (void)x; return 0; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_f64")
      ? ("template <typename T> inline double al_f64(const T& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (std::is_arithmetic_v<D> && !std::is_same_v<D, bool>) return static_cast<double>(x);\n" + "  else if constexpr (std::is_same_v<D, AlVal>) return static_cast<double>(x);\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_f64(*x) : 0.0;\n" + "  else { (void)x; return 0.0; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_str")
      ? ("template <typename T> inline std::string al_str(const T& x) {\n" + "  using D = std::decay_t<T>;\n" + "  if constexpr (std::is_same_v<D, std::string>) return x;\n" + "  else if constexpr (std::is_array_v<std::remove_reference_t<T>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<T>>>, char>) return std::string(x);\n" + "  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return x ? std::string(x) : std::string{};\n" + "  else if constexpr (std::is_same_v<D, std::string_view>) return std::string(x);\n" + "  else if constexpr (std::is_same_v<D, bool>) return x ? \"t\" : \"nil\";\n" + "  else if constexpr (std::is_integral_v<D>) return std::to_string(static_cast<int64_t>(x));\n" + "  else if constexpr (std::is_floating_point_v<D>) return std::to_string(static_cast<double>(x));\n" + "  else if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) return x.name;\n" + "  else if constexpr (std::is_same_v<D, AlVal>) return static_cast<std::string>(x);\n" + "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_str(*x) : std::string(\"nil\");\n" + "  else { (void)x; return {}; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_at")
      ? ("template <typename C, typename I> inline auto al_at(const C& c, const I& idx) {\n" + "  using D = std::decay_t<C>;\n" + "  const int64_t raw = al_int(idx);\n" + "  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, std::string_view>) {\n" + "    const int64_t n = static_cast<int64_t>(c.size());\n" + "    const int64_t k = raw < 0 ? raw + n : raw;\n" + "    if (k < 0 || k >= n) throw std::out_of_range(\"al_at\");\n" + "    return static_cast<int64_t>(static_cast<unsigned char>(c[static_cast<std::size_t>(k)]));\n" + "  } else if constexpr (requires { c.size(); c[std::size_t{0}]; typename D::value_type; }) {\n" + "    const int64_t n = static_cast<int64_t>(c.size());\n" + "    const int64_t k = raw < 0 ? raw + n : raw;\n" + "    if (k < 0 || k >= n) throw std::out_of_range(\"al_at\");\n" + "    return c[static_cast<std::size_t>(k)];\n" + "  } else { (void)c; (void)raw; return AlVal{}; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_at_c")
      ? ("template <std::size_t I, typename C> inline auto al_at_c(const C& c) {\n" + "  using D = std::decay_t<C>;\n" + "  if constexpr (requires { std::tuple_size<D>::value; }) {\n" + "    if constexpr (I < std::tuple_size_v<D>) return std::get<I>(c);\n" + "    else return AlVal{};\n" + "  } else { return al_at(c, static_cast<int64_t>(I)); }\n" + "}\n")
      : ""
  ) + (
    used.has("al_nth")
      ? "template <typename C, typename I> inline auto al_nth(const C& c, const I& i) { return al_at(c, i); }\n"
      : ""
  ) + (
    used.has("al_vec_ref")
      ? "template <typename C, typename I> inline auto al_vec_ref(const C& c, const I& i) { return al_at(c, i); }\n"
      : ""
  ) + (
    used.has("al_vec_get_or")
      ? ("template <typename C, typename I, typename D> inline auto al_vec_get_or(const C& c, const I& idx, const D& d) {\n" + "  using DC = std::decay_t<C>;\n" + "  if constexpr (requires { c.size(); c[std::size_t{0}]; } && !std::is_same_v<DC, std::string>) {\n" + "    using E = typename DC::value_type;\n" + "    const int64_t n = static_cast<int64_t>(c.size()), raw = al_int(idx), k = raw < 0 ? raw + n : raw;\n" + "    return (k >= 0 && k < n) ? c[static_cast<std::size_t>(k)] : static_cast<E>(d);\n" + "  } else { (void)c; (void)idx; return AlVal(d); }\n" + "}\n")
      : ""
  ) + (
    used.has("al_vec_from_list")
      ? ("template <typename C> inline auto al_vec_from_list(const C& xs) {\n" + "  using D = std::decay_t<C>;\n" + "  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<D, std::string>) return xs;\n" + "  else { (void)xs; return std::vector<AlVal>{}; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_i64_vec_from_list")
      ? "template <typename C> inline std::vector<int64_t> al_i64_vec_from_list(const C&) { return {}; }\n"
      : ""
  ) + (
    used.has("al_f64_vec_from_list")
      ? "template <typename C> inline std::vector<double> al_f64_vec_from_list(const C&) { return {}; }\n"
      : ""
  ) + (
    used.has("al_f32_vec_from_list")
      ? "template <typename C> inline std::vector<float> al_f32_vec_from_list(const C&) { return {}; }\n"
      : ""
  ) + (
    used.has("al_i32_vec_from_list")
      ? "template <typename C> inline std::vector<int32_t> al_i32_vec_from_list(const C&) { return {}; }\n"
      : ""
  ) + (
    used.has("al_u8_vec_from_list")
      ? "template <typename C> inline std::vector<uint8_t> al_u8_vec_from_list(const C&) { return {}; }\n"
      : ""
  ) + (
    used.has("al_vec_sum")
      ? ("template <typename C> inline auto al_vec_sum(const C& xs) {\n" + "  using D = std::decay_t<C>;\n" + "  if constexpr (requires { xs.begin(); xs.end(); typename D::value_type; requires !std::is_same_v<D, std::string> && std::is_arithmetic_v<typename D::value_type>; }) {\n" + "    using R = std::conditional_t<std::is_floating_point_v<typename D::value_type>, double, int64_t>;\n" + "    R acc = 0; for (const auto& v : xs) acc += static_cast<R>(v); return acc;\n" + "  } else { (void)xs; return int64_t{0}; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_i32_vec_make")
      ? "inline std::vector<int32_t> al_i32_vec_make(int64_t n, int64_t v) { return std::vector<int32_t>(static_cast<std::size_t>(n > 0 ? n : 0), static_cast<int32_t>(v)); }\n"
      : ""
  ) + (
    used.has("al_i64_vec_make")
      ? "inline std::vector<int64_t> al_i64_vec_make(int64_t n, int64_t v) { return std::vector<int64_t>(static_cast<std::size_t>(n > 0 ? n : 0), v); }\n"
      : ""
  ) + (
    used.has("al_f64_vec_make")
      ? "inline std::vector<double> al_f64_vec_make(int64_t n, double v) { return std::vector<double>(static_cast<std::size_t>(n > 0 ? n : 0), v); }\n"
      : ""
  ) + (
    used.has("al_f32_vec_make")
      ? "inline std::vector<float> al_f32_vec_make(int64_t n, double v) { return std::vector<float>(static_cast<std::size_t>(n > 0 ? n : 0), static_cast<float>(v)); }\n"
      : ""
  ) + (
    used.has("al_u8_vec_make")
      ? "inline std::vector<uint8_t> al_u8_vec_make(int64_t n, int64_t v) { return std::vector<uint8_t>(static_cast<std::size_t>(n > 0 ? n : 0), static_cast<uint8_t>(v)); }\n"
      : ""
  ) + (
    used.has("al_vec_make")
      ? "inline std::vector<AlVal> al_vec_make(int64_t n, AlVal v) { return std::vector<AlVal>(static_cast<std::size_t>(n > 0 ? n : 0), std::move(v)); }\n"
      : ""
  ) + (
    used.has("al_vec_set")
      ? ("template <typename C, typename I, typename V> inline C al_vec_set(C c, const I& idx, const V& v) {\n" + "  if constexpr (requires { c.size(); c[std::size_t{0}]; typename C::value_type; }) {\n" + "    using E = typename C::value_type;\n" + "    const int64_t k = al_int(idx);\n" + "    if (k >= 0 && k < static_cast<int64_t>(c.size())) {\n" + "      if constexpr (std::is_integral_v<E> && !std::is_same_v<E, bool>) c[static_cast<std::size_t>(k)] = static_cast<E>(al_int(v));\n" + "      else if constexpr (std::is_floating_point_v<E>) c[static_cast<std::size_t>(k)] = static_cast<E>(al_f64(v));\n" + "      else c[static_cast<std::size_t>(k)] = static_cast<E>(v);\n" + "    }\n" + "  } else { (void)idx; (void)v; }\n" + "  return c;\n" + "}\n")
      : ""
  ) + (
    used.has("al_vec_push")
      ? ("template <typename C, typename V> inline C al_vec_push(C c, V&& v) {\n" + "  if constexpr (requires { typename C::value_type; c.push_back(static_cast<typename C::value_type>(v)); }) c.push_back(static_cast<typename C::value_type>(std::forward<V>(v)));\n" + "  else { (void)v; }\n" + "  return c;\n" + "}\n")
      : ""
  ) + (
    used.has("al_vec_dot")
      ? ("template <typename C> inline auto al_vec_dot(const C& a, const C& b) {\n" + "  using E = typename std::decay_t<C>::value_type;\n" + "  using R = std::conditional_t<std::is_floating_point_v<E>, double, int64_t>;\n" + "  R acc = 0; const std::size_t n = a.size() < b.size() ? a.size() : b.size();\n" + "  for (std::size_t i = 0; i < n; ++i) acc += static_cast<R>(a[i]) * static_cast<R>(b[i]);\n" + "  return acc;\n" + "}\n")
      : ""
  ) + (
    used.has("al_u8_vec_find")
      ? ("template <typename C> inline int64_t al_u8_vec_find(const C& v, int64_t byte_val, int64_t start) {\n" + "  for (int64_t i = start < 0 ? 0 : start; i < static_cast<int64_t>(v.size()); ++i) {\n" + "    if (static_cast<int64_t>(v[static_cast<std::size_t>(i)]) == byte_val) return i;\n" + "  }\n" + "  return -1;\n" + "}\n")
      : ""
  ) + (
    used.has("al_append")
      ? ("template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {\n" + "  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());\n" + "  else { (void)b; }\n" + "  return a;\n" + "}\n")
      : ""
  ) + (
    used.has("al_member")
      ? ("template <typename X, typename C> inline bool al_member(const X& x, const C& xs) {\n" + "  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {\n" + "    for (const auto& e : xs) { if (al_equal(x, e)) return true; }\n" + "    return false;\n" + "  } else { (void)x; (void)xs; return false; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_assoc")
      ? "template <typename K, typename C> inline AlVal al_assoc(const K&, const C&) { return nullptr; }\n"
      : ""
  ) + (
    used.has("al_len")
      ? ("template <typename C> inline int64_t al_len(const C& c) {\n" + "  using D = std::decay_t<C>;\n" + "  if constexpr (requires { c.size(); }) return static_cast<int64_t>(c.size());\n" + "  else if constexpr (requires { c.is_str(); requires std::is_same_v<std::decay_t<decltype(c.sv)>, std::string>; }) return c.is_str() ? static_cast<int64_t>(c.sv.size()) : 0;\n" + "  else if constexpr (requires { c.has_value(); *c; }) return c.has_value() ? al_len(*c) : int64_t{0};\n" + "  else if constexpr (requires { std::tuple_size<D>::value; }) { (void)c; return static_cast<int64_t>(std::tuple_size_v<D>); }\n" + "  else if constexpr (std::is_array_v<std::remove_reference_t<C>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<C>>>, char>) return static_cast<int64_t>(std::string_view(c).size());\n" + "  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return c ? static_cast<int64_t>(std::string_view(c).size()) : 0;\n" + "  else { (void)c; return 0; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_sub")
      ? ("template <typename C, typename I1, typename I2> inline auto al_sub(const C& c, const I1& a, const I2& b) {\n" + "  using D = std::decay_t<C>;\n" + "  const int64_t lo0 = al_int(a), hi0 = al_int(b);\n" + "  if constexpr (std::is_same_v<D, std::string>) {\n" + "    const int64_t n = static_cast<int64_t>(c.size());\n" + "    const int64_t lo = lo0 < 0 ? 0 : (lo0 > n ? n : lo0);\n" + "    const int64_t hi = hi0 < lo ? lo : (hi0 > n ? n : hi0);\n" + "    return c.substr(static_cast<std::size_t>(lo), static_cast<std::size_t>(hi - lo));\n" + "  } else if constexpr (requires { c.begin(); c.size(); }) {\n" + "    const int64_t n = static_cast<int64_t>(c.size());\n" + "    const int64_t lo = lo0 < 0 ? 0 : (lo0 > n ? n : lo0);\n" + "    const int64_t hi = hi0 < lo ? lo : (hi0 > n ? n : hi0);\n" + "    return D(c.begin() + lo, c.begin() + hi);\n" + "  } else { (void)c; (void)lo0; (void)hi0; return AlVal{}; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_cat")
      ? ("template <typename... Args> inline std::string al_cat(const Args&... args) {\n" + "  std::string out;\n" + "  (out.append(al_str(args)), ...);\n" + "  return out;\n" + "}\n")
      : ""
  ) + (
    used.has("al_get")
      ? ("template <typename M, typename K> inline auto al_get(const M& m, const K& k) {\n" + "  using DM = std::decay_t<M>;\n" + "  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {\n" + "    auto it = m.find(static_cast<typename DM::key_type>(k));\n" + "    return it != m.end() ? it->second : typename DM::mapped_type{};\n" + "  } else { (void)m; (void)k; return AlVal{}; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_map_get_or")
      ? ("template <typename M, typename K, typename D> inline auto al_map_get_or(const M& m, const K& k, const D& d) {\n" + "  using DM = std::decay_t<M>;\n" + "  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {\n" + "    auto it = m.find(static_cast<typename DM::key_type>(k));\n" + "    return it != m.end() ? it->second : static_cast<typename DM::mapped_type>(d);\n" + "  } else { (void)m; (void)k; return AlVal(d); }\n" + "}\n")
      : ""
  ) + (
    used.has("al_put")
      ? ("template <typename M, typename K, typename V> inline auto al_put(const M& m, const K& k, const V& v) {\n" + "  using DM = std::decay_t<M>;\n" + "  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {\n" + "    DM r = m; r[static_cast<typename DM::key_type>(k)] = static_cast<typename DM::mapped_type>(v); return r;\n" + "  } else if constexpr (requires { m.size(); m[std::size_t{0}]; typename DM::value_type; } && !std::is_same_v<DM, std::string>) {\n" + "    DM r = m; const int64_t idx = al_int(k);\n" + "    if (idx >= 0 && idx < static_cast<int64_t>(r.size())) r[static_cast<std::size_t>(idx)] = static_cast<typename DM::value_type>(v);\n" + "    return r;\n" + "  } else { (void)m; (void)k; (void)v; return AlMap{}; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_has")
      ? ("template <typename M, typename K> inline bool al_has(const M& m, const K& k) {\n" + "  using DM = std::decay_t<M>;\n" + "  if constexpr (requires { typename DM::key_type; m.find(static_cast<typename DM::key_type>(k)); }) {\n" + "    return m.find(static_cast<typename DM::key_type>(k)) != m.end();\n" + "  } else { (void)m; (void)k; return false; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_del")
      ? ("template <typename M, typename K> inline auto al_del(const M& m, const K& k) {\n" + "  using DM = std::decay_t<M>;\n" + "  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {\n" + "    DM r = m; r.erase(static_cast<typename DM::key_type>(k)); return r;\n" + "  } else { (void)m; (void)k; return AlMap{}; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_map_keys")
      ? ("template <typename M> inline auto al_map_keys(const M& m) {\n" + "  using DM = std::decay_t<M>;\n" + "  if constexpr (requires { typename DM::key_type; }) {\n" + "    std::vector<typename DM::key_type> out; out.reserve(m.size());\n" + "    for (const auto& kv : m) out.push_back(kv.first);\n" + "    return out;\n" + "  } else { (void)m; return std::vector<AlVal>{}; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_map_vals")
      ? ("template <typename M> inline auto al_map_vals(const M& m) {\n" + "  using DM = std::decay_t<M>;\n" + "  if constexpr (requires { typename DM::mapped_type; }) {\n" + "    std::vector<typename DM::mapped_type> out; out.reserve(m.size());\n" + "    for (const auto& kv : m) out.push_back(kv.second);\n" + "    return out;\n" + "  } else { (void)m; return std::vector<AlVal>{}; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_apply")
      ? "inline AlVal al_apply(const AlVal&, const AlVal&) { return {}; }\n"
      : ""
  ) + (
    used.has("al_assert")
      ? "inline void al_assert(bool ok, const char* kind) { if (!ok) throw std::runtime_error(kind); }\n"
      : ""
  ) + (
    used.has("al_error")
      ? "[[noreturn]] inline AlVal al_error(const AlVal& msg) { throw std::runtime_error(al_str(msg)); }\n"
      : ""
  ) + (
    used.has("al_big_int")
      ? "inline AlVal al_big_int(const char* s) { return std::string(s); }\n"
      : ""
  ) + (
    used.has("al_nan")
      ? "inline double al_nan() { return std::numeric_limits<double>::quiet_NaN(); }\n"
      : ""
  ) + (
    used.has("al_inf")
      ? "inline double al_inf(double sign) { return sign * std::numeric_limits<double>::infinity(); }\n"
      : ""
  ) + (
    used.has("al_catch_return")
      ? "template <typename F> inline AlVal al_catch_return(F&& fn) { try { return fn(); } catch (const AlVal& v) { return v; } }\n"
      : ""
  ) + (
    used.has("al_return_val")
      ? "[[noreturn]] inline AlVal al_return_val(AlVal v) { throw v; }\n"
      : ""
  ) + (
    used.has("al_future")
      ? "template <typename F> inline AlVal al_future(F&& fn) { return fn(); }\n"
      : ""
  ) + (used.has("al_force") ? "inline AlVal al_force(AlVal f) { return f; }\n" : "") + (used.has("al_recv") ? "inline AlVal al_recv() { return nullptr; }\n" : "") + (
    used.has("al_recv_timeout")
      ? "inline AlVal al_recv_timeout(const AlVal&) { return nullptr; }\n"
      : ""
  ) + (used.has("al_quasiquote") ? "inline AlVal al_quasiquote(AlVal x) { return x; }\n" : "") + (used.has("al_unquote") ? "inline AlVal al_unquote(AlVal x) { return x; }\n" : "") + (used.has("al_unquote_splice") ? "inline AlVal al_unquote_splice(AlVal x) { return x; }\n" : "") + (
    used.has("al_values")
      ? ("inline AlVal al_values() { return {}; }\n" + "template <typename First, typename... Rest> inline std::decay_t<First> al_values(First&& first, Rest&&...) { return std::forward<First>(first); }\n")
      : ""
  ) + (
    used.has("al_reverse")
      ? ("template <typename C> inline auto al_reverse(const C& xs) {\n" + "  using D = std::decay_t<C>;\n" + "  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());\n" + "  else return AlVal(xs);\n" + "}\n")
      : ""
  ) + (
    used.has("al_format_sexp")
      ? "inline std::string al_format_sexp(const AlVal&) { return {}; }\n"
      : ""
  ) + (
    used.has("al_string_join")
      ? ("template <typename C> inline std::string al_string_join(const C& xs, const std::string& sep) {\n" + "  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {\n" + "    std::string out; bool first = true;\n" + "    for (const auto& s : xs) { if (!first) out += sep; first = false; out += al_str(s); }\n" + "    return out;\n" + "  } else { (void)xs; (void)sep; return {}; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_string_downcase")
      ? ("inline std::string al_string_downcase(std::string s) {\n" + "  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }\n" + "  return s;\n" + "}\n")
      : ""
  ) + (
    used.has("al_string_find")
      ? ("inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {\n" + "  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;\n" + "  const auto pos = s.find(pat, static_cast<std::size_t>(start));\n" + "  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);\n" + "}\n")
      : ""
  ) + (
    used.has("al_string_eq_at")
      ? ("inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {\n" + "  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;\n" + "  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;\n" + "}\n")
      : ""
  ) + (
    used.has("al_string_ref")
      ? ("inline std::string al_string_ref(const std::string& s, int64_t idx) {\n" + "  const int64_t n = static_cast<int64_t>(s.size()), k = idx < 0 ? idx + n : idx;\n" + "  if (k < 0 || k >= n) throw std::out_of_range(\"al_string_ref\");\n" + "  return std::string(1, s[static_cast<std::size_t>(k)]);\n" + "}\n")
      : ""
  ) + (
    used.has("al_sha256")
      ? "inline std::string al_sha256(const std::string&) { return std::string(32, '\\0'); }\n"
      : ""
  ) + (
    used.has("al_hmac_sha256")
      ? "inline std::string al_hmac_sha256(const std::string&, const std::string&) { return std::string(32, '\\0'); }\n"
      : ""
  ) + (used.has("al_print") ? "inline AlVal al_print(const AlVal&) { return nullptr; }\n" : "") + (
    used.has("al_bytes_concat")
      ? ("template <typename C> inline std::string al_bytes_concat(const C& xs) {\n" + "  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {\n" + "    std::string out; for (const auto& s : xs) out += al_str(s); return out;\n" + "  } else { (void)xs; return {}; }\n" + "}\n")
      : ""
  ) + (
    used.has("al_bytes_byte")
      ? "inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }\n"
      : ""
  ) + (
    used.has("al_bytes_find_byte")
      ? ("inline int64_t al_bytes_find_byte(const std::string& s, int64_t start, int64_t b) {\n" + "  if (start < 0 || static_cast<std::size_t>(start) >= s.size()) return -1;\n" + "  const auto pos = s.find(static_cast<char>(b & 255), static_cast<std::size_t>(start));\n" + "  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);\n" + "}\n")
      : ""
  ) + (
    used.has("al_bytes_skip_ws")
      ? ("inline int64_t al_bytes_skip_ws(const std::string& s, int64_t i) {\n" + "  while (i >= 0 && static_cast<std::size_t>(i) < s.size()) {\n" + "    const unsigned char c = static_cast<unsigned char>(s[static_cast<std::size_t>(i)]);\n" + "    if (c == 32 || c == 9 || c == 10 || c == 13) ++i; else break;\n" + "  }\n" + "  return i;\n" + "}\n")
      : ""
  ) + (
    used.has("al_bytes_scan_atom")
      ? ("inline int64_t al_bytes_scan_atom(const std::string& s, int64_t i) {\n" + "  while (i >= 0 && static_cast<std::size_t>(i) < s.size()) {\n" + "    const unsigned char c = static_cast<unsigned char>(s[static_cast<std::size_t>(i)]);\n" + "    if (c <= 32 || c == '(' || c == ')' || c == '\"' || c == ';') break;\n" + "    ++i;\n" + "  }\n" + "  return i;\n" + "}\n")
      : ""
  ) + (
    used.has("al_bytes_u32_at")
      ? ("inline int64_t al_bytes_u32_at(const std::string& s, int64_t i) {\n" + "  if (i < 0 || static_cast<std::size_t>(i) + 4 > s.size()) return 0;\n" + "  const auto k = static_cast<std::size_t>(i);\n" + "  return static_cast<int64_t>(static_cast<uint32_t>(static_cast<unsigned char>(s[k])) |\n" + "    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 1])) << 8) |\n" + "    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 2])) << 16) |\n" + "    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 3])) << 24));\n" + "}\n")
      : ""
  ) + (
    used.has("al_bytes_u32")
      ? "inline std::string al_bytes_u32(int64_t) { return std::string(4, '\\0'); }\n"
      : ""
  ) + (
    used.has("al_bytes_u64")
      ? "inline std::string al_bytes_u64(int64_t) { return std::string(8, '\\0'); }\n"
      : ""
  ) + (
    used.has("al_bytes_u16")
      ? "inline std::string al_bytes_u16(int64_t) { return std::string(2, '\\0'); }\n"
      : ""
  ) + (
    used.has("al_bytes_i64")
      ? "inline std::string al_bytes_i64(int64_t) { return std::string(8, '\\0'); }\n"
      : ""
  ) + (
    used.has("al_bytes_write_file")
      ? "inline AlVal al_bytes_write_file(const std::string&, const std::string&) { return nullptr; }\n"
      : ""
  ) + (
    used.has("al_bytes_read_file")
      ? "inline std::string al_bytes_read_file(const std::string&) { return {}; }\n"
      : ""
  ) + (
    used.has("al_try")
      ? "template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }\n"
      : ""
  ) + (
    used.has("al_parse_lisp")
      ? "inline AlVal al_parse_lisp(const std::string&) { return {}; }\n"
      : ""
  ) + (
    used.has("al_try_parse_lisp")
      ? "inline std::vector<AlVal> al_try_parse_lisp(const std::string&) { return {}; }\n"
      : ""
  ) + (
    used.has("al_read_file")
      ? "inline std::string al_read_file(const std::string&) { return {}; }\n"
      : ""
  ) + (
    used.has("al_write_file")
      ? "inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }\n"
      : ""
  ) + (
    used.has("al_write_stdout")
      ? "inline AlVal al_write_stdout(const std::string&) { return nullptr; }\n"
      : ""
  ) + (
    used.has("al_write_stderr")
      ? "inline AlVal al_write_stderr(const std::string&) { return nullptr; }\n"
      : ""
  ) + (
    used.has("al_print_err")
      ? "inline AlVal al_print_err(const AlVal&) { return nullptr; }\n"
      : ""
  ) + (
    used.has("al_sys_exec")
      ? "inline std::vector<AlVal> al_sys_exec(const AlVal&, const std::string&) { return {}; }\n"
      : ""
  ) + (used.has("al_sys_time_ns") ? "inline int64_t al_sys_time_ns() { return 0; }\n" : "") + (
    used.has("al_sys_stat")
      ? "inline AlVal al_sys_stat(const std::string&) { return nullptr; }\n"
      : ""
  ) + (
    used.has("al_sys_argv")
      ? "inline std::vector<std::string> al_sys_argv() { return {}; }\n"
      : ""
  ) + (
    used.has("al_sys_env")
      ? "inline AlVal al_sys_env(const std::string&) { return nullptr; }\n"
      : ""
  ) + (
    used.has("al_sys_mkdir")
      ? "inline int64_t al_sys_mkdir(const std::string&) { return 0; }\n"
      : ""
  ) + (
    used.has("al_sys_unlink")
      ? "inline int64_t al_sys_unlink(const std::string&) { return 0; }\n"
      : ""
  ) + (
    used.has("al_sys_rmdir")
      ? "inline int64_t al_sys_rmdir(const std::string&) { return 0; }\n"
      : ""
  ) + (
    used.has("al_sys_exit")
      ? "[[noreturn]] inline void al_sys_exit(int64_t) { throw std::runtime_error(\"exit\"); }\n"
      : ""
  ) + (used.has("al_sys_getpid") ? "inline int64_t al_sys_getpid() { return 0; }\n" : "") + (
    used.has("al_sys_sleep_ms")
      ? "inline AlVal al_sys_sleep_ms(int64_t) { return nullptr; }\n"
      : ""
  ) + (used.has("al_self") ? "inline AlPid<> al_self() { return 0; }\n" : "") + (used.has("al_make_pid") ? "inline AlPid<> al_make_pid(int64_t, int64_t) { return 0; }\n" : "") + (
    used.has("al_spawn")
      ? "template <typename... Args> inline AlPid<> al_spawn(Args&&...) { return 0; }\n"
      : ""
  ) + (
    used.has("al_send")
      ? "inline AlVal al_send(const AlVal&, const AlVal&) { return nullptr; }\n"
      : ""
  ) + (used.has("al_monitor") ? "inline AlVal al_monitor(const AlVal&) { return nullptr; }\n" : "") + (
    used.has("al_node_listen")
      ? "template <typename... Args> inline AlVal al_node_listen(Args&&...) { return nullptr; }\n"
      : ""
  ) + (
    used.has("al_node_connect")
      ? "template <typename... Args> inline AlVal al_node_connect(Args&&...) { return nullptr; }\n"
      : ""
  ) + (
    used.has("al_node_send")
      ? "template <typename... Args> inline AlVal al_node_send(Args&&...) { return nullptr; }\n"
      : ""
  ) + (
    used.has("al_pmap")
      ? "inline std::vector<AlVal> al_pmap(const AlVal&, const AlVal&) { return {}; }\n"
      : ""
  ) + (
    used.has("al_pfold")
      ? "inline AlVal al_pfold(const AlVal&, const AlVal&, const AlVal&) { return {}; }\n"
      : ""
  ) + (
    used.has("al_abs")
      ? "template <typename T> inline auto al_abs(const T& x) { if constexpr (std::is_floating_point_v<std::decay_t<T>>) return std::fabs(x); else { const int64_t v = al_int(x); return v < 0 ? static_cast<int64_t>(0ULL - static_cast<uint64_t>(v)) : v; } }\n"
      : ""
  ) + (
    used.has("al_min")
      ? "template <typename A, typename B> inline auto al_min(const A& a, const B& b) { return a < b ? a : b; }\n"
      : ""
  ) + (
    used.has("al_max")
      ? "template <typename A, typename B> inline auto al_max(const A& a, const B& b) { return a > b ? a : b; }\n"
      : ""
  ) + (used.has("al_sqrt") ? "inline double al_sqrt(double x) { return std::sqrt(x); }\n" : "") + (used.has("al_floor") ? "inline double al_floor(double x) { return std::floor(x); }\n" : "") + (used.has("al_ceil") ? "inline double al_ceil(double x) { return std::ceil(x); }\n" : "") + (used.has("al_round") ? "inline double al_round(double x) { return std::round(x); }\n" : "") + (
    used.has("al_jit_call")
      ? "template <typename... Args> inline AlVal al_jit_call(Args&&...) { return {}; }\n"
      : ""
  ) + (
    used.has("al_get_if")
      ? ("template <template <typename...> class V, typename T> struct al_is_spec_of : std::false_type {};\n" + "template <template <typename...> class V, typename... Args> struct al_is_spec_of<V, V<Args...>> : std::true_type {};\n" + "template <template <typename...> class V, typename... Alts> struct al_find_spec { using type = void; };\n" + "template <template <typename...> class V, typename Head, typename... Tail>\n" + "struct al_find_spec<V, Head, Tail...> {\n" + "  using type = std::conditional_t<al_is_spec_of<V, Head>::value, Head, typename al_find_spec<V, Tail...>::type>;\n" + "};\n" + "template <typename T, typename U> inline const T* al_get_if(const U& x) {\n" + "  using D = std::decay_t<U>;\n" + "  if constexpr (std::is_same_v<D, T>) return &x;\n" + "  else if constexpr (requires { std::get_if<T>(&x); }) return std::get_if<T>(&x);\n" + "  else if constexpr (requires { x.ptr; std::get_if<T>(x.ptr.get()); }) return x.ptr ? std::get_if<T>(x.ptr.get()) : nullptr;\n" + "  else if constexpr (requires { x.ptr; requires std::is_same_v<decltype(x.ptr), std::shared_ptr<T>>; }) return x.ptr.get();\n" + "  else if constexpr (requires { x.template try_as<T>(); }) return x.template try_as<T>();\n" + "  else { (void)x; return nullptr; }\n" + "}\n" + "template <template <typename...> class V, typename... Alts>\n" + "inline auto al_get_if(const std::variant<Alts...>& x) {\n" + "  using Match = typename al_find_spec<V, Alts...>::type;\n" + "  if constexpr (std::is_void_v<Match>) return static_cast<const V<>*>(nullptr);\n" + "  else return std::get_if<Match>(&x);\n" + "}\n" + "template <template <typename...> class V, typename U>\n" + "inline auto al_get_if(const U& x) {\n" + "  using D = std::decay_t<U>;\n" + "  if constexpr (al_is_spec_of<V, D>::value) return &x;\n" + "  else if constexpr (requires { x.ptr; al_get_if<V>(*x.ptr); }) {\n" + "    return x.ptr ? al_get_if<V>(*x.ptr) : static_cast<decltype(al_get_if<V>(*x.ptr))>(nullptr);\n" + "  } else if constexpr (requires { x.template try_as<V<>>(); }) return x.template try_as<V<>>();\n" + "  else { (void)x; return static_cast<const V<>*>(nullptr); }\n" + "}\n")
      : ""
  ) + (
    used.has("al_is")
      ? ("template <typename T, typename U> inline bool al_is(const U& x) { return al_get_if<T>(x) != nullptr; }\n" + "template <template <typename...> class V, typename U> inline bool al_is(const U& x) { return al_get_if<V>(x) != nullptr; }\n")
      : ""
  ));
}

/** Test whether byte `c` is a C++ identifier character (`[A-Za-z0-9_]`). */
export function xarCppIdentByteP(c: unknown): unknown {
  return (
    (al_bool((c >= 97n)) && al_bool((c <= 122n))) ||
    (
      (al_bool((c >= 65n)) && al_bool((c <= 90n))) ||
      ((al_bool((c >= 48n)) && al_bool((c <= 57n))) || al_bool((c === 95n)))
    )
  );
}

/** Advance `i` past C++ identifier characters `[A-Za-z0-9_]` starting inside `s`. */
export function xarCppScanIdentEnd(s: unknown, i: unknown, n: unknown): unknown {
  if (((i < n) && al_truthy(xarCppIdentByteP(al_at(s, i))))) {
    return xarCppScanIdentEnd(s, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/** Single linear scan over `body` jumping directly between `"al_"` tokens via `string-find` to detect all referenced `al_*` helpers in one pass. */
export function xarCppScanAlLoop(body: unknown, pos: unknown, n: unknown, hset: unknown, acc: unknown): unknown {
  const hit = stringFind(body, "al_", pos);
  if ((hit < 0n)) {
    return acc;
  } else {
    const prevOk = (
      al_bool((hit === 0n)) ||
      al_bool((!(al_truthy(xarCppIdentByteP(al_at(body, al_wrap((hit - 1n))))))))
    );
    const end = xarCppScanIdentEnd(body, al_wrap((hit + 3n)), n);
    const nextOk = (
      (end < n)
        ? (() => {
          const c = al_at(body, end);
          return (al_bool((c === 40n)) || al_bool((c === 60n)));
        })()
        : null
    );
    const acc2 = (
      (al_truthy(prevOk) && al_truthy(nextOk))
        ? (() => {
          const tok = al_sub(body, hit, end);
          if (hset.has(tok)) {
            return mapPut(acc, tok, true);
          } else {
            return acc;
          }
        })()
        : acc
    );
    return xarCppScanAlLoop(body, end, n, hset, acc2);
  }
}

/** Single linear scan over `body` jumping between `"Al"` prefixes to detect `AlVal`/`AlSym`/`AlPid`/`AlPair`/`AlMap`/`AlBox`. */
export function xarCppScanAltypesLoop(body: unknown, pos: unknown, n: unknown, tset: unknown, acc: unknown): unknown {
  const hit = stringFind(body, "Al", pos);
  if ((hit < 0n)) {
    return acc;
  } else {
    const prevOk = (
      al_bool((hit === 0n)) ||
      al_bool((!(al_truthy(xarCppIdentByteP(al_at(body, al_wrap((hit - 1n))))))))
    );
    const end = xarCppScanIdentEnd(body, al_wrap((hit + 2n)), n);
    const acc2 = (
      al_truthy(prevOk)
        ? (() => {
          const tok = al_sub(body, hit, end);
          if (tset.has(tok)) {
            return mapPut(acc, tok, true);
          } else {
            return acc;
          }
        })()
        : acc
    );
    return xarCppScanAltypesLoop(body, end, n, tset, acc2);
  }
}

/** Compute transitive helper/type dependencies via single-pass linear scanning and emit the selective C++20 runtime prelude. */
export function xarCppRenderPrelude(body: unknown): unknown {
  const n = al_len(body);
  const hset = xarListToSet(xarCppHelperNames());
  const tset = xarListToSet(["AlVal", "AlSym", "AlPid", "AlPair", "AlMap", "AlBox"]);
  const u0a = xarCppScanAlLoop(body, 0n, n, hset, new Map());
  const u0b = ((stringFind(body, "sexp(", 0n) >= 0n) ? mapPut(u0a, "sexp", true) : u0a);
  const u0 = xarCppScanAltypesLoop(body, 0n, n, tset, u0b);
  const u1 = (u0.has("al_is") ? mapPut(u0, "al_get_if", true) : u0);
  const u2 = ((u1.has("al_and") || u1.has("al_or")) ? mapPut(u1, "al_truthy", true) : u1);
  const u3 = (
    (u2.has("al_truthy") || u2.has("al_is_list") || u2.has("al_list_empty"))
      ? mapPut(u2, "al_is_null", true)
      : u2
  );
  const u3b = (u3.has("al_is_list") ? mapPut(u3, "al_is_pair", true) : u3);
  const u3c = (u3b.has("al_is_pid") ? mapPut(u3b, "al_is_int", true) : u3b);
  const u4 = (
    (u3c.has("al_error") ||
      u3c.has("al_cat") ||
      u3c.has("al_string_join") ||
      u3c.has("al_bytes_concat"))
      ? mapPut(u3c, "al_str", true)
      : u3c
  );
  const u4b = (
    (u4.has("al_at_c") || u4.has("al_nth") || u4.has("al_vec_ref"))
      ? mapPut(u4, "al_at", true)
      : u4
  );
  const u4c = (
    (u4b.has("al_at") ||
      u4b.has("al_vec_get_or") ||
      u4b.has("al_vec_set") ||
      u4b.has("al_sub") ||
      u4b.has("al_abs") ||
      u4b.has("al_put"))
      ? mapPut(u4b, "al_int", true)
      : u4b
  );
  const u4d = (u4c.has("al_vec_set") ? mapPut(u4c, "al_f64", true) : u4c);
  const u4e = (u4d.has("al_member") ? mapPut(u4d, "al_equal", true) : u4d);
  const u5 = (
    (u4e.has("al_self") || u4e.has("al_make_pid") || u4e.has("al_spawn"))
      ? mapPut(u4e, "AlPid", true)
      : u4e
  );
  const u6 = (u5.has("al_cons") ? mapPut(u5, "AlPair", true) : u5);
  const u7 = ((u6.has("al_put") || u6.has("al_del")) ? mapPut(u6, "AlMap", true) : u6);
  const needsVal = (
    al_bool(u7.has("AlVal")) ||
    (
      al_bool(u7.has("AlPair")) ||
      (
        al_bool(u7.has("AlMap")) ||
        (
          al_bool(u7.has("sexp")) ||
          (
            al_bool(u7.has("al_list")) ||
            (
              al_bool(u7.has("al_is_null")) ||
              (
                al_bool(u7.has("al_and")) ||
                (
                  al_bool(u7.has("al_or")) ||
                  (
                    al_bool(u7.has("al_if")) ||
                    (
                      al_bool(u7.has("al_div")) ||
                      (
                        al_bool(u7.has("al_fx_div")) ||
                        (
                          al_bool(u7.has("al_mod")) ||
                          (
                            al_bool(u7.has("al_shl")) ||
                            (
                              al_bool(u7.has("al_shr")) ||
                              (
                                al_bool(u7.has("al_fx_add")) ||
                                (
                                  al_bool(u7.has("al_fx_sub")) ||
                                  (
                                    al_bool(u7.has("al_fx_mul")) ||
                                    (
                                      al_bool(u7.has("al_fx_neg")) ||
                                      (
                                        al_bool(u7.has("al_neg")) ||
                                        (
                                          al_bool(u7.has("al_eq")) ||
                                          (
                                            al_bool(u7.has("al_equal")) ||
                                            (
                                              al_bool(u7.has("al_cons")) ||
                                              (
                                                al_bool(u7.has("al_head")) ||
                                                (
                                                  al_bool(u7.has("al_tail")) ||
                                                  (
                                                    al_bool(u7.has("al_list_head_or")) ||
                                                    (
                                                      al_bool(u7.has("al_at")) ||
                                                      (
                                                        al_bool(u7.has("al_at_c")) ||
                                                        (
                                                          al_bool(u7.has("al_vec_get_or")) ||
                                                          (
                                                            al_bool(u7.has("al_vec_from_list")) ||
                                                            (
                                                              al_bool(u7.has("al_vec_make")) ||
                                                              (
                                                                al_bool(u7.has("al_sub")) ||
                                                                (
                                                                  al_bool(u7.has("al_int")) ||
                                                                  (
                                                                    al_bool(u7.has("al_f64")) ||
                                                                    (
                                                                      al_bool(u7.has("al_str")) ||
                                                                      (
                                                                        al_bool(u7.has("al_get")) ||
                                                                        (
                                                                          al_bool(u7.has("al_map_get_or")) ||
                                                                          (
                                                                            al_bool(u7.has("al_map_keys")) ||
                                                                            (
                                                                              al_bool(u7.has("al_map_vals")) ||
                                                                              (
                                                                                al_bool(u7.has("al_apply")) ||
                                                                                (
                                                                                  al_bool(u7.has("al_error")) ||
                                                                                  (
                                                                                    al_bool(u7.has("al_big_int")) ||
                                                                                    (
                                                                                      al_bool(u7.has("al_catch_return")) ||
                                                                                      (
                                                                                        al_bool(u7.has("al_return_val")) ||
                                                                                        (
                                                                                          al_bool(u7.has("al_future")) ||
                                                                                          (
                                                                                            al_bool(u7.has("al_force")) ||
                                                                                            (
                                                                                              al_bool(u7.has("al_recv")) ||
                                                                                              (
                                                                                                al_bool(u7.has("al_recv_timeout")) ||
                                                                                                (
                                                                                                  al_bool(u7.has("al_quasiquote")) ||
                                                                                                  (
                                                                                                    al_bool(u7.has("al_unquote")) ||
                                                                                                    (
                                                                                                      al_bool(u7.has("al_unquote_splice")) ||
                                                                                                      (
                                                                                                        al_bool(u7.has("al_values")) ||
                                                                                                        (
                                                                                                          al_bool(u7.has("al_reverse")) ||
                                                                                                          (
                                                                                                            al_bool(u7.has("al_format_sexp")) ||
                                                                                                            (
                                                                                                              al_bool(u7.has("al_print")) ||
                                                                                                              (
                                                                                                                al_bool(u7.has("al_print_err")) ||
                                                                                                                (
                                                                                                                  al_bool(u7.has("al_bytes_write_file")) ||
                                                                                                                  (
                                                                                                                    al_bool(u7.has("al_try")) ||
                                                                                                                    (
                                                                                                                      al_bool(u7.has("al_parse_lisp")) ||
                                                                                                                      (
                                                                                                                        al_bool(u7.has("al_try_parse_lisp")) ||
                                                                                                                        (
                                                                                                                          al_bool(u7.has("al_write_file")) ||
                                                                                                                          (
                                                                                                                            al_bool(u7.has("al_write_stdout")) ||
                                                                                                                            (
                                                                                                                              al_bool(u7.has("al_write_stderr")) ||
                                                                                                                              (
                                                                                                                                al_bool(u7.has("al_sys_exec")) ||
                                                                                                                                (
                                                                                                                                  al_bool(u7.has("al_sys_stat")) ||
                                                                                                                                  (
                                                                                                                                    al_bool(u7.has("al_sys_env")) ||
                                                                                                                                    (
                                                                                                                                      al_bool(u7.has("al_sys_sleep_ms")) ||
                                                                                                                                      (
                                                                                                                                        al_bool(u7.has("al_send")) ||
                                                                                                                                        (
                                                                                                                                          al_bool(u7.has("al_monitor")) ||
                                                                                                                                          (
                                                                                                                                            al_bool(u7.has("al_node_listen")) ||
                                                                                                                                            (
                                                                                                                                              al_bool(u7.has("al_node_connect")) ||
                                                                                                                                              (
                                                                                                                                                al_bool(u7.has("al_node_send")) ||
                                                                                                                                                (
                                                                                                                                                  al_bool(u7.has("al_pmap")) ||
                                                                                                                                                  (al_bool(u7.has("al_pfold")) || (al_bool(u7.has("al_jit_call")) || al_bool(u7.has("al_assoc"))))
                                                                                                                                                )
                                                                                                                                              )
                                                                                                                                            )
                                                                                                                                          )
                                                                                                                                        )
                                                                                                                                      )
                                                                                                                                    )
                                                                                                                                  )
                                                                                                                                )
                                                                                                                              )
                                                                                                                            )
                                                                                                                          )
                                                                                                                        )
                                                                                                                      )
                                                                                                                    )
                                                                                                                  )
                                                                                                                )
                                                                                                              )
                                                                                                            )
                                                                                                          )
                                                                                                        )
                                                                                                      )
                                                                                                    )
                                                                                                  )
                                                                                                )
                                                                                              )
                                                                                            )
                                                                                          )
                                                                                        )
                                                                                      )
                                                                                    )
                                                                                  )
                                                                                )
                                                                              )
                                                                            )
                                                                          )
                                                                        )
                                                                      )
                                                                    )
                                                                  )
                                                                )
                                                              )
                                                            )
                                                          )
                                                        )
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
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
  const u8 = (al_truthy(needsVal) ? mapPut(u7, "AlVal", true) : u7);
  if ((al_len(mapKeys(u8)) === 0n)) {
    return "";
  } else {
    return ("// Alien C++20 lightweight runtime declarations\n" + xarCppPreludeCode(u8) + "\n");
  }
}

/** Check whether `needle` appears in the tiny `prelude` first before scanning `body`. */
export function xarCppHasInEither(prelude: unknown, body: unknown, needle: unknown): unknown {
  return al_or(xarStrContainsP(prelude, needle), () => xarStrContainsP(body, needle));
}

/** Emit minimal standard C++20 `#include` headers, probing the small prelude before scanning `body`. */
export function xarCppRenderIncludes(prelude: unknown, body: unknown): unknown {
  const needCmath = al_or(
    xarStrContainsP(prelude, "std::isnan"),
    () => al_or(
      xarStrContainsP(prelude, "std::sqrt"),
      () => al_or(
        xarStrContainsP(prelude, "std::floor"),
        () => al_or(
          xarStrContainsP(prelude, "std::ceil"),
          () => al_or(xarStrContainsP(prelude, "std::round"), () => xarStrContainsP(prelude, "std::fabs"))
        )
      )
    )
  );
  const needCstddef = al_or(
    xarCppHasInEither(prelude, body, "std::size_t"),
    () => xarCppHasInEither(prelude, body, "std::nullptr_t")
  );
  const needLimits = xarCppHasInEither(prelude, body, "std::numeric_limits");
  const needStdexcept = al_or(
    xarCppHasInEither(prelude, body, "std::runtime_error"),
    () => xarStrContainsP(prelude, "std::out_of_range")
  );
  const needSv = xarStrContainsP(prelude, "std::string_view");
  const needTuple = al_or(
    xarCppHasInEither(prelude, body, "std::tuple"),
    () => xarStrContainsP(body, "std::make_tuple")
  );
  const needTt = al_or(
    xarStrContainsP(prelude, "std::is_"),
    () => al_or(
      xarStrContainsP(prelude, "std::decay_t"),
      () => al_or(
        xarStrContainsP(prelude, "std::enable_if_t"),
        () => al_or(
          xarStrContainsP(prelude, "std::conditional_t"),
          () => al_or(
            xarStrContainsP(body, "std::type_identity_t"),
            () => xarStrContainsP(body, "std::decay_t")
          )
        )
      )
    )
  );
  const needConcepts = al_or(
    xarCppHasInEither(prelude, body, "std::convertible_to"),
    () => xarCppHasInEither(prelude, body, "std::same_as")
  );
  return ((al_truthy(needCmath) ? "#include <cmath>\n" : "") + (al_truthy(needConcepts) ? "#include <concepts>\n" : "") + (al_truthy(needCstddef) ? "#include <cstddef>\n" : "") + "#include <cstdint>\n" + "#include <functional>\n" + (al_truthy(needLimits) ? "#include <limits>\n" : "") + "#include <memory>\n" + "#include <optional>\n" + (al_truthy(needStdexcept) ? "#include <stdexcept>\n" : "") + "#include <string>\n" + (al_truthy(needSv) ? "#include <string_view>\n" : "") + (al_truthy(needTuple) ? "#include <tuple>\n" : "") + (al_truthy(needTt) ? "#include <type_traits>\n" : "") + "#include <unordered_map>\n" + "#include <utility>\n" + "#include <variant>\n" + "#include <vector>\n\n");
}

/** Emit the C++20 view summary header comment and optional file-level effect summary. */
export function xarCppRenderBanner(stats: unknown): unknown {
  const df = al_at(stats, 0n);
  const st = al_at(stats, 1n);
  const ef = al_at(stats, 2n);
  const head_2 = ("// [Alien pure view (cpp) | " + al_str(df) + " fns, " + al_str(st) + " structs | " + al_str(ef) + " effectful]\n");
  const eff = xarFormatEffects(stats);
  const effLine = ((eff === null) ? "" : ("// effects: " + eff + "\n"));
  return (head_2 + effLine + "\n");
}

/** Record a PascalCase declared type name in `stbl`'s scope-keyed `__cpp_decl_types_*` set for C-C3 template-param disambiguation. */
export function xarCppRecordDeclType(modPfx: unknown, pname: unknown, stbl: unknown): unknown {
  const key = ((modPfx === null) ? "__cpp_decl_types_top" : ("__cpp_decl_types_" + modPfx));
  const cur = stbl.get(key);
  const m = ((cur === null) ? new Map() : cur);
  return mapPut(stbl, key, mapPut(m, pname, true));
}

/** Extract field type expressions (or `nil` for untyped fields) from a struct/variant field list. */
export function xarCppExtractFieldTys(fields: unknown, acc: unknown): unknown {
  if ((!pairp(fields))) {
    return reverse(acc);
  } else {
    const [_fs, hasTy, ty] = xarSplitTypedItem(head(fields));
    return xarCppExtractFieldTys(tail(fields), cons((al_truthy(hasTy) ? ty : null), acc));
  }
}

/** Register `<struct>-<field>` accessor mappings (and boxed field flags for `->` access) in `stbl`. */
export function xarCppPrescanStructAccs(modPfx: unknown, slow: unknown, fields: unknown, boxSet: unknown, kw: unknown, stbl: unknown): unknown {
  if ((!pairp(fields))) {
    return stbl;
  } else {
    const [fsym, hasTy, ty] = xarSplitTypedItem(head(fields));
    const fraw = al_str(fsym);
    const flow = stringDowncase(fraw);
    const akey = ((modPfx === null) ? (slow + "-" + flow) : (modPfx + "/" + slow + "-" + flow));
    const cfld = xarCppSanitizeIdent(fraw, kw);
    const accs0 = stbl.get("__cpp_accs");
    const accs1 = mapPut(((accs0 === null) ? new Map() : accs0), akey, cfld);
    const s1 = mapPut(stbl, "__cpp_accs", accs1);
    const isBx = (
      al_truthy(hasTy)
        ? (
          (!(boxSet === null))
            ? al_or(
              (
                symbolp(ty)
                  ? (() => {
                    const [_b, nm] = xarStripBang(stringDowncase(al_str(ty)));
                    return al_bool(boxSet.has(nm));
                  })()
                  : null
              ),
              () => (
                pairp(ty)
                  ? (
                    symbolp(head(ty))
                      ? (() => {
                        const [_b, hn] = xarStripBang(stringDowncase(al_str(head(ty))));
                        return al_bool(boxSet.has(hn));
                      })()
                      : null
                  )
                  : null
              )
            )
            : null
        )
        : null
    );
    const s2 = (
      al_truthy(isBx)
        ? (() => {
          const bx0 = s1.get("__cpp_acc_boxed");
          return mapPut(s1, "__cpp_acc_boxed", mapPut(((bx0 === null) ? new Map() : bx0), akey, true));
        })()
        : s1
    );
    return xarCppPrescanStructAccs(modPfx, slow, tail(fields), boxSet, kw, s2);
  }
}

/** Register a qualified predicate entry `(cons mod-pfx pshort)` under `pkey` in `stbl["__cpp_preds"]`. */
export function xarCppPutPred(pkey: unknown, modPfx: unknown, pshort: unknown, stbl: unknown): unknown {
  const pm0 = stbl.get("__cpp_preds");
  return mapPut(stbl, "__cpp_preds", mapPut(((pm0 === null) ? new Map() : pm0), pkey, cons(modPfx, pshort)));
}

/** Collect lowercased names of all `struct`/`defstruct`/`data`/`deftype` declared in a scope for boxed-accessor prescan. */
export function xarCppPrescanScopeTypes(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      (al_truthy(xarStrEq2(al_str(head(f)), "struct", "defstruct")) ||
        al_truthy(xarStrEq2(al_str(head(f)), "data", "deftype"))) &&
      (xarProperListLen(f) >= 2n) &&
      (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
      const [_ts, traw, _tps] = xarSplitTypeHdr(head(tail(f)));
      return xarCppPrescanScopeTypes(tail(forms), mapPut(acc, stringDowncase(traw), true));
    } else {
      return xarCppPrescanScopeTypes(tail(forms), acc);
    }
  }
}

/** Record C++20 generic/single/renamed ADT variant metadata, owner types, field types, qualified predicates, and declared type names in `stbl`. */
export function xarCppPrescanDataVariants(vs: unknown, modPfx: unknown, tlow: unknown, tname: unknown, tps: unknown, isMulti: unknown, tarity: unknown, boxSet: unknown, kw: unknown, stbl: unknown): unknown {
  if ((!pairp(vs))) {
    return stbl;
  } else {
    const v = head(vs);
    const vraw = (pairp(v) ? al_str(head(v)) : al_str(v));
    const vlow = stringDowncase(vraw);
    const vkey = ((modPfx === null) ? vlow : (modPfx + "/" + vlow));
    const vshort0 = xarCppDeclPascal(vraw, modPfx, stbl, kw);
    const same = (al_equal(tlow, vlow) || al_equal(xarCppShortTypeName(tname), vshort0));
    const vshort = ((al_truthy(same) && al_truthy(isMulti)) ? (vshort0 + "Variant") : vshort0);
    const s0 = xarCppRecordDeclType(modPfx, vshort, xarCppRecordDeclType(modPfx, vshort0, mapPut(stbl, ("__cpp_vowner___adt_" + vkey), tname)));
    const s1 = ((al_truthy(same) && (!al_truthy(isMulti))) ? mapPut(s0, ("__cpp_single___adt_" + vkey), true) : ((al_truthy(same) && al_truthy(isMulti)) ? (() => {
      const ren = ((modPfx === null) ? vshort : (xarCppFmtModPath(modPfx, kw) + "::" + vshort));
      return mapPut(s0, ("__cpp_vrename___adt_" + vkey), ren);
    })() : s0));
    const s2 = (
      (tarity > 0n)
        ? mapPut(mapPut(s1, ("__cpp_vgeneric___adt_" + vkey), tname), ("__cpp_vtarity___adt_" + vkey), tarity)
        : s1
    );
    const ftys = (pairp(v) ? xarCppExtractFieldTys(tail(v), null) : null);
    const s2b = (
      (pairp(v) && (!(ftys === null)))
        ? mapPut(s2, ("__cpp_vinfo___adt_" + vkey), cons(tps, ftys))
        : s2
    );
    const s3 = (pairp(v) ? xarCppPrescanStructAccs(modPfx, vlow, tail(v), boxSet, kw, s2b) : s2b);
    const pkey = ((modPfx === null) ? (vlow + "-p") : (modPfx + "/" + vlow + "-p"));
    const s4 = xarCppPutPred(pkey, modPfx, vshort, s3);
    return xarCppPrescanDataVariants(tail(vs), modPfx, tlow, tname, tps, isMulti, tarity, boxSet, kw, s4);
  }
}

/** Prescan C++20 structs, ADTs, type aliases, field accessors, qualified predicates, `-> bool` functions, and param types into `stbl`. */
export function xarCppPrescanExtrasLoop(forms: unknown, modPfx: unknown, kw: unknown, stbl: unknown, cases: unknown, scopeTys: unknown, definedTys: unknown): unknown {
  if ((forms === null)) {
    return stbl;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarCppPrescanExtrasLoop(rem, modPfx, kw, stbl, cases, scopeTys, definedTys);
    } else {
      const hn = al_str(head(f));
      const flen = xarProperListLen(f);
      if ((al_equal(hn, "module") && (flen >= 2n) && symbolp(head(tail(f))))) {
        const mpfx = stringDowncase(al_str(head(tail(f))));
        const mtys = xarCppPrescanScopeTypes(tail(tail(f)), new Map());
        const s1 = xarCppPrescanExtrasLoop(tail(tail(f)), mpfx, kw, stbl, cases, mtys, new Map());
        return xarCppPrescanExtrasLoop(rem, modPfx, kw, s1, cases, scopeTys, definedTys);
      } else if ((al_truthy(xarStrEq2(hn, "struct", "defstruct")) &&
        (flen >= 2n) &&
        (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
        const [_ssym, sraw, _tps] = xarSplitTypeHdr(head(tail(f)));
        const slow = stringDowncase(sraw);
        const menv = xarEnvWithMod(xarCppEnvEmpty(stbl), modPfx, new Map(), new Map());
        const sshort = xarCppDeclPascal(sraw, modPfx, stbl, kw);
        const fields = xarStructFieldsCtx(f, stbl, new Map(), xarEnvToModCtx(menv));
        const undefSet = mapPut(xarCppDiffSets(mapKeys(scopeTys), definedTys, new Map()), slow, true);
        const s0 = xarCppRecordDeclType(modPfx, sshort, stbl);
        const s1 = xarCppPrescanStructAccs(modPfx, slow, fields, undefSet, kw, s0);
        const pkey = ((modPfx === null) ? (slow + "-p") : (modPfx + "/" + slow + "-p"));
        const s2 = xarCppPutPred(pkey, modPfx, sshort, s1);
        return xarCppPrescanExtrasLoop(rem, modPfx, kw, s2, cases, scopeTys, mapPut(definedTys, slow, true));
      } else if ((al_truthy(xarStrEq2(hn, "data", "deftype")) &&
        (flen >= 2n) &&
        (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
        const [_tsym, traw, tps0] = xarSplitTypeHdr(head(tail(f)));
        const [vtps, _evs] = xarPartitionTparams(tps0);
        const vs = tail(tail(f));
        const tlow = stringDowncase(traw);
        const stbl0 = (al_equal(hn, "deftype") ? xarPrescanDataVariants(tlow, vs, stbl, cases, modPfx) : stbl);
        const tshort = xarCppDeclPascal(traw, modPfx, stbl0, kw);
        const tname = ((modPfx === null) ? tshort : (xarCppFmtModPath(modPfx, kw) + "::" + tshort));
        const isMulti = (pairp(vs) && pairp(tail(vs)));
        const tarity = xarProperListLen(vtps);
        const undefSet = mapPut(xarCppDiffSets(mapKeys(scopeTys), definedTys, new Map()), tlow, true);
        const s0 = xarCppRecordDeclType(modPfx, tshort, stbl0);
        const s0b = (
          (tarity === 0n)
            ? xarCppPutPred(((modPfx === null) ? (tlow + "-p") : (modPfx + "/" + tlow + "-p")), modPfx, tshort, s0)
            : s0
        );
        const s1 = xarCppPrescanDataVariants(vs, modPfx, tlow, tname, vtps, isMulti, tarity, undefSet, kw, s0b);
        return xarCppPrescanExtrasLoop(rem, modPfx, kw, s1, cases, scopeTys, mapPut(definedTys, tlow, true));
      } else if ((al_equal(hn, "type") &&
        (flen >= 3n) &&
        (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
        const [_tsym, traw, tps] = xarSplitTypeHdr(head(tail(f)));
        const cname = xarCppDeclPascal(traw, modPfx, stbl, kw);
        const s0 = xarCppRecordDeclType(modPfx, cname, stbl);
        const s1 = (
          (tps === null)
            ? (() => {
              const menv = xarEnvWithMod(xarCppEnvEmpty(s0), modPfx, new Map(), new Map());
              const rhs = xarCppRenderType(head(tail(tail(f))), kw, menv, s0);
              const al0 = s0.get("__cpp_aliases");
              const al1 = ((al0 === null) ? new Map() : al0);
              const al2 = (
                (modPfx === null)
                  ? mapPut(al1, cname, rhs)
                  : mapPut(mapPut(al1, (modPfx + "::" + cname), rhs), (xarCppFmtModPath(modPfx, kw) + "::" + cname), rhs)
              );
              return mapPut(s0, "__cpp_aliases", al2);
            })()
            : s0
        );
        return xarCppPrescanExtrasLoop(rem, modPfx, kw, s1, cases, scopeTys, definedTys);
      } else if (((flen >= 3n) &&
        (al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local")) &&
        al_truthy(xarFnHdrP(head(tail(f)))))) {
        const [_fsym, fraw, tps0] = xarSplitFnHdr(head(tail(f)));
        const [vtps, evs] = xarPartitionTparams(tps0);
        const params = head(tail(tail(f)));
        const rest = tail(tail(tail(f)));
        const evset = ((evs === null) ? null : xarTparamStrsToSet(evs, new Map()));
        const vtpset = ((vtps === null) ? null : xarTparamStrsToSet(vtps, new Map()));
        const ptys = (pairp(params) ? xarGoExtractParamTys(params, stbl, null) : null);
        const flow = stringDowncase(fraw);
        const fkey = ((modPfx === null) ? flow : (modPfx + "/" + flow));
        const s1 = (
          (ptys === null)
            ? stbl
            : (() => {
              const pm0 = stbl.get("__cpp_fn_ptys");
              return mapPut(stbl, "__cpp_fn_ptys", mapPut(((pm0 === null) ? new Map() : pm0), fkey, [modPfx, vtpset, ptys]));
            })()
        );
        const [hasRet, rawRet, _hc, _cs, _rq, _en, _dc, _body] = xarSplitDefunPartsEv(rest, evset);
        const isBool = (
          al_truthy(hasRet)
            ? (symbolp(rawRet) ? xarStrEq2(stringDowncase(al_str(rawRet)), "bool", "boolean") : null)
            : null
        );
        const isOpt = (
          al_truthy(hasRet)
            ? (
              pairp(rawRet) &&
              (symbolp(head(rawRet)) && al_equal(stringDowncase(al_str(head(rawRet))), "?"))
            )
            : null
        );
        const menv = (
          (modPfx === null)
            ? xarCppEnvEmpty(s1)
            : xarEnvWithMod(xarCppEnvEmpty(s1), modPfx, new Map(), new Map())
        );
        const isLst = (al_truthy(hasRet) ? xarCppAlienTyIsListP(rawRet, menv, s1) : null);
        const s2 = (
          al_truthy(isBool)
            ? (() => {
              const bm0 = s1.get("__cpp_fn_bool");
              return mapPut(s1, "__cpp_fn_bool", mapPut(((bm0 === null) ? new Map() : bm0), fkey, true));
            })()
            : s1
        );
        const s3 = (
          al_truthy(isOpt)
            ? (() => {
              const om0 = s2.get("__cpp_fn_opt");
              return mapPut(s2, "__cpp_fn_opt", mapPut(((om0 === null) ? new Map() : om0), fkey, true));
            })()
            : s2
        );
        const s4 = (
          al_truthy(isLst)
            ? (() => {
              const lm0 = s3.get("__cpp_fn_list");
              return mapPut(s3, "__cpp_fn_list", mapPut(((lm0 === null) ? new Map() : lm0), fkey, true));
            })()
            : s3
        );
        return xarCppPrescanExtrasLoop(rem, modPfx, kw, s4, cases, scopeTys, definedTys);
      } else {
        return xarCppPrescanExtrasLoop(rem, modPfx, kw, stbl, cases, scopeTys, definedTys);
      }
    }
  }
}

/** Entrypoint for C++20 extra prescan collecting scope types, aliases, accessors, predicates, and function signatures. */
export function xarCppPrescanExtras(forms: unknown, modPfx: unknown, kw: unknown, stbl: unknown, cases: unknown): unknown {
  const stys = xarCppPrescanScopeTypes(forms, new Map());
  return xarCppPrescanExtrasLoop(forms, modPfx, kw, stbl, cases, stys, new Map());
}

/** Full C++20 rendering pipeline combining prescan, injective mangling, scope ordering, forward decls, single-pass prelude, includes, and UTF-8 hygiene. */
export function xarRenderCppProgramFull(forms: unknown, annotate: unknown, cases: unknown, docs: unknown): unknown {
  const r = (() => {
    const stats = xarPrescanWithCases(forms, cases);
    const stblBase = al_at(stats, 7n);
    const kw = xarCppBuildMangle(forms, stblBase);
    const stbl0 = xarFixPascalCollisions(mapPut(stblBase, "__kw_cpp", kw));
    const stbl = xarCppPrescanExtras(forms, null, kw, stbl0, cases);
    const banner = xarCppRenderBanner(stats);
    const env0 = xarCppEnvSeedTopDefs(forms, xarCppEnvEmpty(stbl));
    const body = xarCppRenderScope(forms, env0, stbl, annotate, docs, "t:");
    const prelude = xarCppRenderPrelude(body);
    const incs = xarCppRenderIncludes(prelude, body);
    const full = (prelude + body);
    const out = xarCppFixUtf8(((al_len(body) === 0n) ? (banner + incs) : (banner + incs + full)));
    return [out, al_at(stats, 0n), al_at(stats, 1n), al_at(stats, 2n), xarCountLines(out)];
  })();
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_at(r, 3n), al_at(r, 4n)];
}

/** Render parsed Alien forms to C++20 without raw-source docblocks. */
export function xarRenderCppProgram(forms: unknown, annotate: unknown, cases: unknown): unknown {
  return xarRenderCppProgramFull(forms, annotate, cases, new Map());
}

/** Render an Alien file to C++20 using raw source text to preserve declaration casing and `///` docblocks. */
export function xarRenderCppProgramSrc(src: unknown, forms: unknown, annotate: unknown): unknown {
  return xarRenderCppProgramFull(forms, annotate, xarScanDeclCases(src), xarScanDocblocks(src));
}

