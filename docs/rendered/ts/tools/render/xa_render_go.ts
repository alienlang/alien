// [Alien pure view (ts) | 179 fns, 0 structs | 0 effectful]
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
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_list_head_or(xs: any, d: any): any { // head of list or default
  if (xs === null || xs === undefined) return d;
  if (!Array.isArray(xs)) throw new TypeError("list-head-or: expected list");
  return xs.length === 0 ? d : xs[0];
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Build tab indentation strings in 4-tab chunks for Go nesting depths beyond the fast-path cache. */
export function xarGoTabsLoop(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return bytesConcat(acc);
  } else if ((n >= 4n)) {
    return xarGoTabsLoop(al_wrap((n - 4n)), cons("\t\t\t\t", acc));
  } else {
    return xarGoTabsLoop(al_wrap((n - 1n)), cons("\t", acc));
  }
}

/** Return gofmt-style tab indentation for a Go nesting level, fast-pathing depths 0..6. */
export function xarGoIndent(lvl: unknown): unknown {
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
export function xarGoHexByte(cc: unknown): unknown {
  return ("\\x" + xarHexNibble(((cc >> 4n) & 15n)) + xarHexNibble((cc & 15n)));
}

/** Map ASCII control characters, quotes, and backslashes to canonical Go double-quoted string escapes. */
export function xarGoEscAscii(cc: unknown): unknown {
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
export function xarGoEscapeStrLoop(s: unknown, i: unknown, n: unknown, seg: unknown, acc: unknown): unknown {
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
export function xarGoEscapeStr(s: unknown): unknown {
  return xarGoEscapeStrLoop(s, 0n, al_len(s), 0n, null);
}

/**
 * Ensure final Go source has zero raw NUL bytes and zero invalid UTF-8 bytes anywhere
 * (including comments/docblocks/annotations).
 */
export function xarGoFixUtf8Loop(s: unknown, i: unknown, n: unknown, seg: unknown, acc: unknown): unknown {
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
export function xarGoFixUtf8(s: unknown): unknown {
  return xarGoFixUtf8Loop(s, 0n, al_len(s), 0n, null);
}

/** Return the set of Go reserved keywords that mangled identifiers must avoid colliding with. */
export function xarGoKwMap(): ReadonlyMap<unknown, unknown> {
  return xarListToSet(
    [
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
    ]
  );
}

/** List all `al*` runtime helper functions that the selective Go prelude can emit on demand. */
export function xarGoHelperNames(): XarStrlist {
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
    "alShl",
    "alShr",
    "alAt",
    "alVecRef",
    "alVecGetOr",
    "alVecFromList",
    "alVecSum",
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
export function xarGoInternalNames(): XarStrset {
  return xarListToSet(
    xarAppendFast(
      [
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
      ],
      xarGoHelperNames()
    )
  );
}

/** Map Lisp punctuation (`?`, `!`, `+`, `/`, etc.) to readable camelCase tokens for Go identifiers. */
export function xarGoSanSpecial(cc: unknown): unknown {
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
export function xarGoSanLoop(s: unknown, i: unknown, n: unknown, capNext: unknown, acc: unknown): unknown {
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
export function xarGoAllUnderP(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else if ((al_at(s, i) === 95n)) {
    return xarGoAllUnderP(s, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/** Ensure a Go identifier is non-empty, not underscore-only, does not start with a digit, and appends `_` on keyword collisions. */
export function xarGoFixHead(s: unknown, kw: unknown): unknown {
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
export function xarGoFmtModSegs(segs: unknown, kw: unknown, acc: unknown): unknown {
  if ((segs === null)) {
    return reverse(acc);
  } else {
    return xarGoFmtModSegs(tail(segs), kw, cons(xarGoSanitizeIdent(head(segs), kw), acc));
  }
}

/** Format a dotted Alien module path as a dot-joined sequence of sanitized Go identifiers. */
export function xarGoFmtModPath(modraw: unknown, kw: unknown): unknown {
  const segs = xarSplitDotLoop(modraw, 0n, al_len(modraw), 0n, null);
  const fsegs = xarGoFmtModSegs(segs, kw, null);
  return stringJoin(fsegs, ".");
}

/** Compute the base lowerCamelCase Go identifier for a raw symbol, preserving qualified `mod/member` paths when valid. */
export function xarGoSanitizeIdentBase(raw: unknown, kw: unknown): unknown {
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
    if (((sl > 0n) &&
      (al_wrap((sl + 1n)) < n) &&
      al_truthy(xarQualPrefixOk(raw, al_sub(raw, 0n, sl), kw)))) {
      const pfx = al_sub(raw, 0n, sl);
      const mem = al_sub(raw, al_wrap((sl + 1n)), n);
      return (xarGoFmtModPath(pfx, kw) + "." + xarGoSanitizeIdent(mem, kw));
    } else {
      return xarGoFixHead(xarGoSanLoop(raw, 0n, n, null, null), kw);
    }
  }
}

/** Look up the injective mangled Go identifier via `scache` fast path, `mg:` override, or base sanitization. */
export function xarGoSanitizeIdent(raw: unknown, kw: unknown): unknown {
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
        return xarGoSanitizeIdentBase(raw, kw);
      }
    }
  }
}

/** Convert a raw Alien name to a keyword-safe PascalCase Go identifier for types and generic parameters. */
export function xarGoPascalIdent(raw: unknown, kw: unknown): unknown {
  const base = xarPascalLoop(raw, 0n, al_len(raw), true, null);
  return xarGoFixHead(base, kw);
}

/** Uppercase an ASCII leading lowercase letter so Go struct fields are exported. */
export function xarGoUcfirst(s: unknown): unknown {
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
export function xarGoFieldName(raw: unknown, kw: unknown): unknown {
  const base = xarGoSanitizeIdent(raw, kw);
  if (al_equal(base, "_")) {
    return "_";
  } else {
    return xarGoFixHead(xarGoUcfirst(base), kw);
  }
}

/** Collect user-defined function and macro names across top-level and module forms to guard Go predeclared/helper names. */
export function xarGoUserDefsLoop(stk: unknown, acc: unknown): unknown {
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
      return xarGoUserDefsLoop(rest, mapPut(acc, al_str(head(tail(f))), true));
    } else if ((al_eq(head(f), sym("module")) && pairp(tail(f)))) {
      return xarGoUserDefsLoop(xarAppendFast(tail(tail(f)), rest), acc);
    } else {
      return xarGoUserDefsLoop(rest, acc);
    }
  }
}

/** Precompute base Go identifiers and a raw-to-base map in one pass so collision assignment avoids re-sanitizing symbols. */
export function xarGoMangleBasesAndMap(names: unknown, kw: unknown, bases: unknown, bmap: unknown): unknown {
  if ((names === null)) {
    return [bases, bmap];
  } else {
    const raw = head(names);
    const b = xarGoSanitizeIdentBase(raw, kw);
    return xarGoMangleBasesAndMap(tail(names), kw, mapPut(bases, b, true), mapPut(bmap, raw, b));
  }
}

/** Assign unique Go identifiers across all symbols while populating the `scache` memo table for slash-free names. */
export function xarGoMangleAssign2(names: unknown, kw: unknown, bases: unknown, bmap: unknown, taken: unknown, ov: unknown, scache: unknown, udefs: unknown): unknown {
  if ((names === null)) {
    return [taken, ov, scache];
  } else {
    const raw = head(names);
    const b = bmap.get(raw);
    const ownerOk = (al_equal(taken.get(b), sym("internal")) && al_bool((udefs.get(raw) === null)));
    const cacheable = al_bool((bytesFindByte(raw, 0n, 47n) < 0n));
    if ((al_equal(raw, "_") || (!taken.has(b)) || al_truthy(ownerOk))) {
      return xarGoMangleAssign2(tail(names), kw, bases, bmap, mapPut(taken, b, raw), ov, (al_truthy(cacheable) ? mapPut(scache, raw, b) : scache), udefs);
    } else {
      const cand = xarMangleFresh(b, 2n, taken, bases);
      return xarGoMangleAssign2(tail(names), kw, bases, bmap, mapPut(taken, cand, raw), mapPut(ov, ("mg: " + raw), cand), (al_truthy(cacheable) ? mapPut(scache, raw, cand) : scache), udefs);
    }
  }
}

/** Build the per-program Go keyword, `scache`, and injective mangling map preventing symbol, builtin, and helper collisions. */
export function xarGoBuildMangle(forms: unknown, stbl: unknown): unknown {
  const kw00 = mapPut(xarGoKwMap(), "qm-on", true);
  const kw0 = xarTopSlashMarks(stbl, xarMergeMap(kw00, xarQualModsLoop(forms, new Map())));
  const names = xarCollectSyms(forms, null, new Map(), null);
  const udefs = xarGoUserDefsLoop(forms, new Map());
  const inames = xarGoInternalNames();
  const res0 = mapPut(xarListToSet(xarGoHelperNames()), "_", true);
  const taken0 = xarMarkInternal(mapKeys(inames), res0);
  const kw1 = xarMangleMarksPfx(mapKeys(inames), "int: ", kw0);
  const [bases, bmap] = xarGoMangleBasesAndMap(names, kw0, new Map(), new Map());
  const [taken, ov, scache] = xarGoMangleAssign2(names, kw0, bases, bmap, taken0, new Map(), new Map(), udefs);
  return mapPut(xarMangleMarks(mapKeys(taken), xarMergeMap(kw1, ov)), sym("scache"), scache);
}

/** Fetch the prebuilt Go mangling/keyword table from the symbol table, falling back to the base keyword set. */
export function xarGoStblKw(stbl: unknown): unknown {
  const k = ((stbl === null) ? null : stbl.get("__kw_go"));
  if ((k === null)) {
    return xarGoKwMap();
  } else {
    return k;
  }
}

/** Detect when a file consists of a single top-level `(module ...)` form so its name can drive the Go `package` clause. */
export function xarGoDetectSoleMod(forms: unknown): unknown {
  if ((pairp(forms) &&
    (tail(forms) === null) &&
    pairp(head(forms)) &&
    symbolp(head(head(forms))) &&
    al_equal(al_str(head(head(forms))), "module") &&
    pairp(tail(head(forms))) &&
    symbolp(head(tail(head(forms)))))) {
    return stringDowncase(al_str(head(tail(head(forms)))));
  } else {
    return null;
  }
}

/** Return the final segment of a dot-split module name list. */
export function xarGoLastDotSeg(segs: unknown): unknown {
  if ((tail(segs) === null)) {
    return head(segs);
  } else {
    return xarGoLastDotSeg(tail(segs));
  }
}

/** Filter a module segment down to lowercase ASCII letters, digits, and underscores for a valid Go package name. */
export function xarGoPkgCleanLoop(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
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
export function xarGoPkgName(soleMod: unknown, kw: unknown): unknown {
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
export function xarGoSoleModP(mlow: unknown, stbl: unknown): unknown {
  return (
    al_bool((!(mlow === null))) &&
    (al_bool((!(stbl === null))) && al_equal(mlow, stbl.get("__go_sole_mod")))
  );
}

/** Join sanitized dot-separated module segments with `_` for flattened multi-module Go function prefixes. */
export function xarGoModFlatSegs(segs: unknown, kw: unknown, acc: unknown): unknown {
  if ((segs === null)) {
    return stringJoin(reverse(acc), "_");
  } else {
    return xarGoModFlatSegs(tail(segs), kw, cons(xarGoSanitizeIdent(head(segs), kw), acc));
  }
}

/** Compute the flattened lowercase module prefix placed before `__` for Go functions outside a sole module. */
export function xarGoModFlatPfx(mlow: unknown, kw: unknown): unknown {
  return xarGoModFlatSegs(xarSplitDotLoop(mlow, 0n, al_len(mlow), 0n, null), kw, null);
}

/** Concatenate PascalCase segments of a module path for flattened Go type prefixes. */
export function xarGoModPascalSegs(segs: unknown, kw: unknown, acc: unknown): unknown {
  if ((segs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xarGoModPascalSegs(tail(segs), kw, cons(xarGoPascalIdent(head(segs), kw), acc));
  }
}

/** Compute the flattened PascalCase module prefix placed before `__` for Go structs and ADTs outside a sole module. */
export function xarGoModPascalPfx(mlow: unknown, kw: unknown): unknown {
  return xarGoModPascalSegs(xarSplitDotLoop(mlow, 0n, al_len(mlow), 0n, null), kw, null);
}

/** Create a fresh Go lexical scope environment backed by the symbol table's mangling map. */
export function xarGoEnvEmpty(stbl: unknown): unknown {
  return [new Map(), new Map(), xarGoStblKw(stbl), null, new Map(), new Map()];
}

/** Allocate a collision-free Go local variable name, appending numeric suffixes when shadowing an in-scope or internal name. */
export function xarGoEnvAlloc(rawSym: unknown, env: unknown): unknown {
  const raw = (symbolp(rawSym) ? al_str(rawSym) : "_v");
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
export function xarGoEnvAllocWild(rawSym: unknown, env: unknown): unknown {
  const raw = (symbolp(rawSym) ? al_str(rawSym) : "_");
  if (al_equal(raw, "_")) {
    return ["_", env];
  } else {
    return xarGoEnvAlloc(rawSym, env);
  }
}

/** Resolve a type or ADT variant name to its Go PascalCase identifier, applying module prefixes and scanned source casing. */
export function xarGoLookupPascal(raw: unknown, env: unknown, stbl: unknown, kw: unknown): unknown {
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
    if (((sl > 0n) &&
      (al_wrap((sl + 1n)) < n) &&
      al_truthy(xarQualPrefixOk(raw, al_sub(raw, 0n, sl), kw)) &&
      (!(al_truthy(xarTopTypeP(raw, stbl)))))) {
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
export function xarGoEnvLookup(raw: unknown, env: unknown, stbl: unknown): unknown {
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
export function xarGoAddUsedIdents(ks: unknown, kw: unknown, used: unknown): unknown {
  if ((ks === null)) {
    return used;
  } else {
    return xarGoAddUsedIdents(tail(ks), kw, mapPut(used, xarGoSanitizeIdent(head(ks), kw), true));
  }
}

/** Update Go scope aliases, unqualified imports, and reserved names from an `(import ...)` form. */
export function xarGoEnvApplyImport(env: unknown, f: unknown, stbl: unknown): unknown {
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
    const u1 = xarGoAddUsedIdents(mapKeys(uq1), kw, xarEnvUsed(env));
    const u2 = mapPut(u1, xarGoSanitizeIdent(apfx, kw), true);
    return xarEnvWithMod(xarEnvWithUsed(env, u2), xarEnvCurmod(env), al1, uq1);
  }
}

/** Record flattened Go function names inside a `(module ...)` body as used identifiers so locals never shadow them. */
export function xarGoCollectModFlatDefs(forms: unknown, kw: unknown, mlow: unknown, stbl: unknown, used: unknown): unknown {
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
export function xarGoCollectTopDefs(forms: unknown, kw: unknown, curmod: unknown, stbl: unknown, used: unknown): unknown {
  if ((forms === null)) {
    return used;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarGoCollectTopDefs(rem, kw, curmod, stbl, used);
    } else {
      const hn = al_str(head(f));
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
        const mlow = stringDowncase(al_str(head(tail(f))));
        const u1 = xarGoCollectModFlatDefs(tail(tail(f)), kw, mlow, stbl, used);
        return xarGoCollectTopDefs(rem, kw, curmod, stbl, u1);
      } else {
        return xarGoCollectTopDefs(rem, kw, curmod, stbl, used);
      }
    }
  }
}

/** Populate the Go lexical rename map with top-level function and macro bindings for calls within the current scope. */
export function xarGoSeedDefNames(forms: unknown, rmap: unknown, kw: unknown, curmod: unknown, stbl: unknown): unknown {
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
export function xarGoEnvSeedTopDefs(forms0: unknown, env: unknown, stbl: unknown): unknown {
  const forms = xarExpandImplForms(forms0, null);
  const kw = xarEnvKw(env);
  const cm = xarEnvCurmod(env);
  const u1 = xarGoCollectTopDefs(forms, kw, cm, stbl, xarEnvUsed(env));
  const rm = xarGoSeedDefNames(forms, xarEnvRmap(env), kw, cm, stbl);
  return [rm, u1, kw, cm, xarEnvAliases(env), xarEnvUnqual(env)];
}

/** Translate a list of Alien type expressions into Go type strings while respecting generic type parameters in scope. */
export function xarGoRenderTypeList(tys: unknown, kw: unknown, env: unknown, stbl: unknown, tpset: unknown, acc: unknown): unknown {
  if ((tys === null)) {
    return reverse(acc);
  } else {
    return xarGoRenderTypeList(tail(tys), kw, env, stbl, tpset, cons(xarGoRenderTypeTp(head(tys), kw, env, stbl, tpset), acc));
  }
}

/**
 * Translate an Alien gradual type (primitives, slices, maps, pairs, closed unions, typed actor
 * handles, funcs, generic ADTs) into Go type syntax.
 */
export function xarGoRenderTypeTp(ty0: unknown, kw: unknown, env: unknown, stbl: unknown, tpset: unknown): unknown {
  const ty = xarCanonOrNilTy(ty0);
  const effTp = xarEffTpset(tpset, stbl);
  if (symbolp(ty)) {
    const [isb, nm] = xarStripBang(stringDowncase(al_str(ty)));
    const rawSym = (al_truthy(isb) ? al_sub(al_str(ty), 1n, al_len(al_str(ty))) : al_str(ty));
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
      return "AlPid[any]";
    } else if ((al_equal(nm, "any") || al_equal(nm, "val") || al_equal(nm, "t"))) {
      return "any";
    } else if ((al_equal(nm, "list") || al_equal(nm, "vec") || al_equal(nm, "vector") || al_equal(nm, "pvec"))) {
      return "[]any";
    } else if (al_equal(nm, "map")) {
      return "map[any]any";
    } else if (al_equal(nm, "pair")) {
      return "AlPair";
    } else if (al_equal(nm, "tuple")) {
      return "[]any";
    } else if (al_equal(nm, "future")) {
      return "any";
    } else {
      return xarGoLookupPascal(rawSym, env, stbl, kw);
    }
  } else if ((pairp(ty) && symbolp(head(ty)))) {
    const [_isb, hn] = xarStripBang(stringDowncase(al_str(head(ty))));
    const args = xarStripEffTypeArgs(tail(ty), hn, stbl, xarEnvToModCtx(env));
    if (al_equal(hn, "?")) {
      const inner = (pairp(args) ? xarGoRenderTypeTp(head(args), kw, env, stbl, tpset) : "any");
      if ((al_equal(inner, "any") ||
        ((al_len(inner) >= 4n) && al_equal(al_sub(inner, 0n, 4n), "any ")) ||
        ((al_len(inner) > 0n) && (al_at(inner, 0n) === 42n)))) {
        return inner;
      } else {
        return ("*" + inner);
      }
    } else if (al_equal(hn, "tuple")) {
      return "[]any";
    } else if (al_equal(hn, "future")) {
      return "any";
    } else if ((al_equal(hn, "list") || al_equal(hn, "vec") || al_equal(hn, "pvec"))) {
      const elem = (pairp(args) ? xarGoRenderTypeTp(head(args), kw, env, stbl, tpset) : "any");
      const vlen = (al_equal(hn, "list") ? -1n : xarVecTailLen(args));
      if ((vlen < 0n)) {
        return ("[]" + elem);
      } else if (al_truthy(xarStrContainsP(elem, "/* len="))) {
        return ("[]" + xarLenCmt(vlen) + " " + elem);
      } else {
        return ("[]" + elem + xarLenCmt(vlen));
      }
    } else if (al_truthy(xarPrimVecHeadP(hn))) {
      const vlen = xarPrimVecLen(args);
      if ((vlen < 0n)) {
        return xarGoRenderTypeTp(head(ty), kw, env, stbl, tpset);
      } else {
        return ("[]" + xarGoPrimVecElem(hn) + xarLenCmt(vlen));
      }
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
      if ((pairp(args) && (tail(args) === null))) {
        return xarGoRenderTypeTp(head(args), kw, env, stbl, tpset);
      } else {
        return "[]any";
      }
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
    } else if (al_equal(hn, "or")) {
      const ts = xarDedupStrs(xarStripBlkCmtsList(xarGoRenderTypeList(xarFlattenOrArgs(args), kw, env, stbl, tpset, null), null));
      if ((ts === null)) {
        return "any";
      } else if ((tail(ts) === null)) {
        return head(ts);
      } else {
        return ("any /* " + stringJoin(ts, " | ") + " */");
      }
    } else if (al_equal(hn, "pid")) {
      if (pairp(args)) {
        return ("AlPid[" + xarGoRenderTypeTp(head(args), kw, env, stbl, tpset) + "]");
      } else {
        return "AlPid[any]";
      }
    } else {
      const cname = xarGoLookupPascal(al_str(head(ty)), env, stbl, kw);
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
export function xarGoRenderType(ty: unknown, kw: unknown, env: unknown, stbl: unknown): unknown {
  return xarGoRenderTypeTp(ty, kw, env, stbl, null);
}

/** Format a Go function return type, mapping `(values ...)` annotations to native Go multi-return tuple syntax. */
export function xarGoRenderRetTypeTp(ty: unknown, kw: unknown, env: unknown, stbl: unknown, tpset: unknown): unknown {
  if ((pairp(ty) && symbolp(head(ty)) && al_equal(stringDowncase(al_str(head(ty))), "values"))) {
    const ts = xarGoRenderTypeList(tail(ty), kw, env, stbl, tpset, null);
    const n = xarProperListLen(ts);
    if ((n === 0n)) {
      return "any";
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
export function xarGoRenderRetType(ty: unknown, kw: unknown, env: unknown, stbl: unknown): unknown {
  return xarGoRenderRetTypeTp(ty, kw, env, stbl, null);
}

/** Check whether a return type annotation is a multi-value `(values ...)` of arity >= 2 for native Go multi-return. */
export function xarGoMultiRetTyP(ty: unknown): unknown {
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

/** Build a parenthesized Go multi-return tuple type of `any` slots for unannotated multi-value functions. */
export function xarGoAnyTuple(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return ("(" + stringJoin(acc, ", ") + ")");
  } else {
    return xarGoAnyTuple(al_wrap((n - 1n)), cons("any", acc));
  }
}

/** Detect tail (values e1 e2 ...) arity for unannotated functions so Go emits multi-return. */
export function xarGoExprValuesArity(e: unknown): unknown {
  if ((!(pairp(e) && symbolp(head(e))))) {
    return 0n;
  } else {
    const hn = al_str(head(e));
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
export function xarGoBodyValuesArity(body: unknown): unknown {
  if ((body === null)) {
    return 0n;
  } else if ((tail(body) === null)) {
    return xarGoExprValuesArity(head(body));
  } else {
    return xarGoBodyValuesArity(tail(body));
  }
}

/** Render an integer literal for Go, wrapping values outside signed 64-bit range in `alBigInt("...")`. */
export function xarGoIntLit(q: unknown): unknown {
  if (((q > 9223372036854775807n) || (q < -9223372036854775808n))) {
    return ("alBigInt(\"" + al_str(q) + "\")");
  } else {
    return al_str(q);
  }
}

/** Render an f64 literal for Go, mapping NaN and +/-Inf to zero-import `alNaN()` and `alInf` helpers. */
export function xarGoF64Lit(x: unknown): unknown {
  const t0 = al_str(x);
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
export function xarGoNumLit(x: unknown): unknown {
  if (f64p(x)) {
    return xarGoF64Lit(x);
  } else {
    return xarGoIntLit(x);
  }
}

/** Fold reversed element expressions into nested `alCons(...)` calls to preserve dotted list tails in Go. */
export function xarGoFoldCons(ritems: unknown, tailStr: unknown): unknown {
  if ((ritems === null)) {
    return tailStr;
  } else {
    return xarGoFoldCons(tail(ritems), ("alCons(" + head(ritems) + ", " + tailStr + ")"));
  }
}

/** Render a quoted list as a Go `[]any{...}` slice literal, falling back to `alCons` chains for dotted tails. */
export function xarGoRenderQuoteList(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return xarFmtDelim("[]any{", "}", reverse(acc), "\t", true, 96n);
  } else if ((pairp(xs) && (!(symbolp(head(xs)) && al_eq(head(xs), sym("__xa_vec_lit")))))) {
    return xarGoRenderQuoteList(tail(xs), cons(xarGoRenderQuote(head(xs)), acc));
  } else {
    return xarGoFoldCons(acc, xarGoRenderQuote(xs));
  }
}

/** Render quoted Alien data into Go literals (`nil`, `true`, `alSym`, slices, or dotted `alCons` pairs). */
export function xarGoRenderQuote(q: unknown): unknown {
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
    return ("alSym(" + xarGoEscapeStr(al_str(q)) + ")");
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

/** Render a quasiquoted list via `alList(...)` or `alCons` chains while threading quasiquote nesting depth. */
export function xarGoRenderQqList(xs: unknown, env: unknown, stbl: unknown, depth: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return ("alList(" + stringJoin(reverse(acc), ", ") + ")");
  } else if (pairp(xs)) {
    return xarGoRenderQqList(tail(xs), env, stbl, depth, cons(xarGoRenderQq(head(xs), env, stbl, depth), acc));
  } else {
    return xarGoFoldCons(acc, xarGoRenderQq(xs, env, stbl, depth));
  }
}

/**
 * Render a quasiquoted template into Go expressions while tracking nesting depth so `unquote` and
 * `unquote-splicing` evaluate only at depth 1 and nested quasiquotes remain quoted data.
 */
export function xarGoRenderQq(q: unknown, env: unknown, stbl: unknown, depth: unknown): unknown {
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
    return ("alSym(" + xarGoEscapeStr(al_str(q)) + ")");
  } else if (vecp(q)) {
    return xarGoRenderQqList(xarVecToList(q), env, stbl, depth, null);
  } else if (pairp(q)) {
    if ((symbolp(head(q)) && al_eq(head(q), sym("unquote")) && pairp(tail(q)))) {
      if ((depth === 1n)) {
        return ("alUnquote(" + xarGoRenderExpr(head(tail(q)), env, stbl) + ")");
      } else {
        return ("alList(alSym(\"unquote\"), " + xarGoRenderQq(head(tail(q)), env, stbl, al_wrap((depth - 1n))) + ")");
      }
    } else if ((symbolp(head(q)) && al_eq(head(q), sym("unquote-splicing")) && pairp(tail(q)))) {
      if ((depth === 1n)) {
        return ("alUnquoteSplice(" + xarGoRenderExpr(head(tail(q)), env, stbl) + ")");
      } else {
        return ("alList(alSym(\"unquote-splicing\"), " + xarGoRenderQq(head(tail(q)), env, stbl, al_wrap((depth - 1n))) + ")");
      }
    } else if ((symbolp(head(q)) && al_eq(head(q), sym("quasiquote")) && pairp(tail(q)))) {
      return ("alList(alSym(\"quasiquote\"), " + xarGoRenderQq(head(tail(q)), env, stbl, al_wrap((depth + 1n))) + ")");
    } else if ((symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit")))) {
      return xarGoRenderQqList(tail(q), env, stbl, depth, null);
    } else {
      return xarGoRenderQqList(q, env, stbl, depth, null);
    }
  } else {
    return xarGoEscapeStr(formatSexp(q));
  }
}

/** Parenthesize a Go subexpression when needed so unary operators or calls bind safely. */
export function xarGoWrapRecv(s: unknown): unknown {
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
export function xarGoRenderCondList(xs: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xarGoRenderCondList(tail(xs), env, stbl, cons(xarGoRenderCond(head(xs), env, stbl), acc));
  }
}

/** Render an expression in Go boolean context using native `!`/`&&`/`||` and wrapping non-booleans in `alTruthy(...)`. */
export function xarGoRenderCond(expr: unknown, env: unknown, stbl: unknown): unknown {
  const hn = ((pairp(expr) && symbolp(head(expr))) ? al_str(head(expr)) : "");
  const local = al_bool((!(xarEnvRmap(env).get(hn) === null)));
  const args = (pairp(expr) ? tail(expr) : null);
  const n = xarProperListLen(args);
  if (((!al_truthy(local)) && al_equal(hn, "not") && (n === 1n))) {
    return ("(!" + xarGoWrapRecv(xarGoRenderCond(head(args), env, stbl)) + ")");
  } else if (((!al_truthy(local)) && al_truthy(xarStrEq2(hn, "and", "or")) && (n >= 2n))) {
    return xarFmtBinChain(
      xarGoRenderCondList(args, env, stbl, null),
      (al_equal(hn, "and") ? "&&" : "||"),
      "\t",
      96n
    );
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
export function xarGoRenderAndor(hn: unknown, args: unknown, env: unknown, stbl: unknown): unknown {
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
export function xarGoInfixOp(hn: unknown): unknown {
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
export function xarGoCmpOpP(op: unknown): unknown {
  return (
    al_equal(op, "<") ||
    (al_equal(op, "<=") || (al_equal(op, ">") || (al_equal(op, ">=") || al_equal(op, "=="))))
  );
}

/** Expand variadic Alien comparisons into pairwise Go `&&` conjunctions. */
export function xarGoRenderCmpChain(op: unknown, vals: unknown, acc: unknown): unknown {
  if (((vals === null) || (tail(vals) === null))) {
    return ("(" + stringJoin(reverse(acc), " && ") + ")");
  } else {
    return xarGoRenderCmpChain(op, tail(vals), cons(("(" + head(vals) + " " + op + " " + head(tail(vals)) + ")"), acc));
  }
}

/** Render an Alien infix call in Go, handling 0-ary identities, unary negation, and variadic comparison chains. */
export function xarGoRenderInfixRaw(hn: unknown, args: unknown, env: unknown, stbl: unknown): unknown {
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
  } else if ((al_truthy(xarStrEq2(hn, "fxshl", "fxshr")) && (n === 2n))) {
    const a0 = xarGoRenderExpr(head(args), env, stbl);
    const a1 = xarGoRenderExpr(head(tail(args)), env, stbl);
    const fn = (al_equal(hn, "fxshl") ? "alShl" : "alShr");
    return (fn + "(" + a0 + ", " + a1 + ")");
  } else {
    const vals = xarGoRenderExprList(args, env, stbl, null);
    return ("(" + stringJoin(vals, (" " + op + " ")) + ")");
  }
}

/** Render a Go infix expression, wrapping fixnum arithmetic ops in `alWrap(...)` to preserve 61-bit wrap semantics. */
export function xarGoRenderInfix(hn: unknown, args: unknown, env: unknown, stbl: unknown): unknown {
  const s = xarGoRenderInfixRaw(hn, args, env, stbl);
  if ((al_truthy(xarFxWrapOpP(hn)) && (xarProperListLen(args) >= 1n))) {
    return ("alWrap(" + s + ")");
  } else {
    return s;
  }
}

/** Render a list of argument expressions into Go expression strings, tolerating improper tails. */
export function xarGoRenderExprList(xs: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if (pairp(xs)) {
    return xarGoRenderExprList(tail(xs), env, stbl, cons(xarGoRenderExpr(head(xs), env, stbl), acc));
  } else {
    return reverse(cons(xarGoRenderExpr(xs, env, stbl), acc));
  }
}

/** Pair alternating key/value Go expressions into `k: v` entries for a Go map literal. */
export function xarGoRenderMapPairs(vals: XarStrlist, acc: XarStrlist): XarStrlist {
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
export function xarGoRenderMapExpr(args: unknown, env: unknown, stbl: unknown): unknown {
  if ((args === null)) {
    return "map[any]any{}";
  } else {
    const vals = xarGoRenderExprList(args, env, stbl, null);
    const pairs = xarGoRenderMapPairs(vals, null);
    return xarFmtDelim("map[any]any{", "}", pairs, "\t", true, 96n);
  }
}

/** Format struct or ADT variant constructor arguments as exported `Field: val` Go composite-literal entries. */
export function xarGoStructLitFields(fnames: unknown, vals: unknown, kw: unknown, acc: unknown): unknown {
  if (((fnames === null) || (vals === null))) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const fnm = xarGoFieldName(al_str(head(fnames)), kw);
    return xarGoStructLitFields(tail(fnames), tail(vals), kw, cons((fnm + ": " + head(vals)), acc));
  }
}

/**
 * Resolve a Go ADT variant struct name, applying any disambiguated `<Name>Variant` rename recorded
 * for multi-variant ADTs that share a variant name with their parent interface.
 */
export function xarGoAdtVname(hn: unknown, env: unknown, stbl: unknown, kw: unknown): unknown {
  const [ak, _bk, _m, _tm] = xarResolveAdtVar(hn, env, stbl);
  const ren = (((!(ak === null)) && (!(stbl === null))) ? stbl.get(("__go_vrename_" + ak)) : null);
  if (stringp(ren)) {
    return ren;
  } else {
    return xarGoLookupPascal(hn, env, stbl, kw);
  }
}

/**
 * Extract the `[T1, T2]` generic type-argument suffix from an instantiated Go type string `ty-str`
 * when it matches `adt-name[...]`, or return `""` otherwise.
 */
export function xarGoExtractTargs(tyStr: unknown, adtName: unknown): unknown {
  if ((stringp(tyStr) &&
    stringp(adtName) &&
    (al_len(tyStr) > al_len(adtName)) &&
    al_truthy(stringEqAt(tyStr, 0n, (adtName + "["))))) {
    return al_sub(tyStr, al_len(adtName), al_len(tyStr));
  } else {
    return "";
  }
}

/**
 * Render an ADT variant constructor call as a Go composite struct literal, applying any multi-variant
 * rename and expected generic type-argument instantiation (e.g. `GBoxVariant[int64]`).
 */
export function xarGoRenderAdtLitTy(hn: unknown, args: unknown, env: unknown, stbl: unknown, expTy: unknown): unknown {
  const [ak, bk, _m, _tm] = xarResolveAdtVar(hn, env, stbl);
  const kw = xarEnvKw(env);
  const vname0 = xarGoAdtVname(hn, env, stbl, kw);
  const adtTname = (((!(ak === null)) && (!(stbl === null))) ? stbl.get(("__go_vgeneric_" + ak)) : null);
  const targs = ((!(adtTname === null)) ? xarGoExtractTargs(expTy, adtTname) : xarGoExtractTargs(expTy, vname0));
  const vname = (vname0 + targs);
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

/** Render an ADT variant constructor call as a Go composite struct literal, naming fields when arity matches. */
export function xarGoRenderAdtLit(hn: unknown, args: unknown, env: unknown, stbl: unknown): unknown {
  return xarGoRenderAdtLitTy(hn, args, env, stbl, null);
}

/**
 * Render function call arguments in Go while passing expected parameter types to direct generic ADT
 * constructor calls and bare zero-field ADT constructors so Go structs receive their type instantiation.
 */
export function xarGoRenderCallArgs(xs: unknown, ptys: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if (pairp(xs)) {
    const a = head(xs);
    const et = (pairp(ptys) ? head(ptys) : null);
    const remPt = ((pairp(ptys) && pairp(tail(ptys))) ? tail(ptys) : ptys);
    const s = (((!(et === null)) &&
      pairp(a) &&
      symbolp(head(a)) &&
      al_truthy(xarAdtCtorHeadP(al_str(head(a)), env, stbl))) ? xarGoRenderAdtLitTy(al_str(head(a)), tail(a), env, stbl, xarGoRenderType(et, xarEnvKw(env), env, stbl)) : (((!(et === null)) &&
      symbolp(a) &&
      (xarEnvRmap(env).get(al_str(a)) === null) &&
      al_truthy(xarAdtZeroFieldInP(a, env, stbl))) ? xarGoRenderAdtLitTy(al_str(a), null, env, stbl, xarGoRenderType(et, xarEnvKw(env), env, stbl)) : xarGoRenderExpr(a, env, stbl)));
    return xarGoRenderCallArgs(tail(xs), remPt, env, stbl, cons(s, acc));
  } else {
    return reverse(cons(xarGoRenderExpr(xs, env, stbl), acc));
  }
}

/** Identify special form heads that local variables must not shadow as ordinary Go function calls. */
export function xarGoSpecialHeadP(hn: unknown): unknown {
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
export function xarGoCompoundFormP(e: unknown): unknown {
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

/**
 * Wrap a statement-oriented Alien form in an immediately invoked Go `func() any { ... }()` expression,
 * clearing any enclosing concrete return type so nested ADT literals are not mis-instantiated.
 */
export function xarGoRenderIife(expr: unknown, env: unknown, stbl: unknown): unknown {
  const stblAny = ((stbl === null) ? null : mapPut(stbl, "__go_cur_ret_ty", null));
  const bstr = xarGoRenderStmts([expr], "ret", 1n, env, stblAny, null, null);
  return ("func() any {\n" + bstr + "}()");
}

/** Render a `(lambda ((x T) y) [-> RetType] body...)` form as a Go anonymous `func(...) RetType { ... }` literal. */
export function xarGoRenderLambdaExpr(params: unknown, rest: unknown, env: unknown, stbl: unknown): unknown {
  const [hasRet, rawRet, body] = xarSplitDefunBody(rest);
  const [pnames, ptypes, hasRest, _preqs, _uniqs, env2] = xarGoBindParams(params, null, env, stbl);
  const [retTyExpr, _hrp, _rpred] = (
  al_truthy(hasRet)
    ? xarSplitRetRefinementTp(rawRet, stbl, xarEffTpset(null, stbl), xarEnvToModCtx(env))
    : [null, null, null]
);
  const kw = xarEnvKw(env);
  const pstr = xarGoFmtParams(pnames, ptypes, hasRest, null);
  const multiRet = (al_truthy(hasRet) ? xarGoMultiRetTyP(retTyExpr) : null);
  const retAnn = (al_truthy(hasRet) ? xarGoRenderRetTypeTp(retTyExpr, kw, env2, stbl, null) : "any");
  const retMode = ((al_equal(retAnn, "any") || (al_len(retAnn) === 0n)) ? "ret" : "ret-typed");
  const stblBody = ((stbl === null) ? null : ((al_equal(retMode, "ret-typed") && (!al_truthy(multiRet))) ? mapPut(stbl, "__go_cur_ret_ty", retAnn) : mapPut(stbl, "__go_cur_ret_ty", null)));
  const retSp = ((al_len(retAnn) === 0n) ? "" : (" " + retAnn));
  const b1 = ((body === null) ? [null] : body);
  const bstr = xarGoRenderStmts(b1, retMode, 1n, env2, stblBody, multiRet, null);
  return ("func(" + pstr + ")" + retSp + " {\n" + bstr + "}");
}

/**
 * Render a Go expression in tail return position, propagating the enclosing function's concrete
 * return type into direct and zero-field generic ADT constructors when present.
 */
export function xarGoRenderRetExpr(expr: unknown, env: unknown, stbl: unknown): unknown {
  const rty = ((stbl === null) ? null : stbl.get("__go_cur_ret_ty"));
  if ((stringp(rty) &&
    (al_len(rty) > 0n) &&
    pairp(expr) &&
    symbolp(head(expr)) &&
    al_truthy(xarAdtCtorHeadP(al_str(head(expr)), env, stbl)))) {
    return xarGoRenderAdtLitTy(al_str(head(expr)), tail(expr), env, stbl, rty);
  } else if ((stringp(rty) &&
    (al_len(rty) > 0n) &&
    symbolp(expr) &&
    (xarEnvRmap(env).get(al_str(expr)) === null) &&
    al_truthy(xarAdtZeroFieldInP(expr, env, stbl)))) {
    return xarGoRenderAdtLitTy(al_str(expr), null, env, stbl, rty);
  } else {
    return xarGoRenderExpr(expr, env, stbl);
  }
}

/**
 * Render a user function call in Go, passing any prescanned parameter types so direct generic ADT
 * constructor arguments receive their expected Go type instantiation.
 */
export function xarGoRenderUserCall(hn: unknown, args: unknown, env: unknown, stbl: unknown): unknown {
  const fn = xarGoEnvLookup(hn, env, stbl);
  const cm = xarEnvCurmod(env);
  const low = stringDowncase(hn);
  const ptys = (
    (stbl === null)
      ? null
      : (() => {
        const h1 = ((cm === null) ? null : stbl.get(("__go_fn_ptys_" + cm + "/" + low)));
        if ((!(h1 === null))) {
          return h1;
        } else {
          return stbl.get(("__go_fn_ptys_" + low));
        }
      })()
  );
  const vals = (
    (ptys === null)
      ? xarGoRenderExprList(args, env, stbl, null)
      : xarGoRenderCallArgs(args, ptys, env, stbl, null)
  );
  return xarFmtDelim((fn + "("), ")", vals, "\t", true, 96n);
}

/** Dispatch symbol-headed call expressions to Go special forms, runtime helpers, ADT constructors, or ordinary function calls. */
export function xarGoRenderBuiltinExpr(expr: unknown, env: unknown, stbl: unknown): unknown {
  const hd = head(expr);
  const args = tail(expr);
  const hn = al_str(hd);
  const n = xarProperListLen(args);
  if (((!al_truthy(xarGoSpecialHeadP(hn))) && (!(xarEnvRmap(env).get(hn) === null)))) {
    return xarGoRenderUserCall(hn, args, env, stbl);
  } else if (al_equal(hn, "quote")) {
    if (pairp(args)) {
      return xarGoRenderQuote(head(args));
    } else {
      return "nil";
    }
  } else if (al_equal(hn, "quasiquote")) {
    if (pairp(args)) {
      return ("alQuasiquote(" + xarGoRenderQq(head(args), env, stbl, 1n) + ")");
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
      al_equal(hn, "f64-vec-ref") ||
      al_equal(hn, "f32-vec-ref") ||
      al_equal(hn, "i32-vec-ref") ||
      al_equal(hn, "u8-vec-ref")) &&
    (n === 2n))) {
    return ("alVecRef(" + xarGoRenderExpr(head(args), env, stbl) + ", " + xarGoRenderExpr(head(tail(args)), env, stbl) + ")");
  } else if (((al_equal(hn, "i64-vec-from-list") ||
      al_equal(hn, "f64-vec-from-list") ||
      al_equal(hn, "f32-vec-from-list") ||
      al_equal(hn, "i32-vec-from-list") ||
      al_equal(hn, "u8-vec-from-list")) &&
    (n === 1n))) {
    return ("alVecFromList(" + xarGoRenderExpr(head(args), env, stbl) + ")");
  } else if (((al_equal(hn, "i64-vec-sum") ||
      al_equal(hn, "f64-vec-sum") ||
      al_equal(hn, "f32-vec-sum") ||
      al_equal(hn, "i32-vec-sum") ||
      al_equal(hn, "u8-vec-sum")) &&
    (n === 1n))) {
    return ("alVecSum(" + xarGoRenderExpr(head(args), env, stbl) + ")");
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
      al_equal(hn, "f64-vec-len") ||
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
    return xarGoRenderUserCall(hn, args, env, stbl);
  }
}

/** Render any Alien expression in value position to a Go expression string, handling atoms, zero-field ADTs, vectors, and calls. */
export function xarGoRenderExpr(expr: unknown, env: unknown, stbl: unknown): unknown {
  if ((expr === null)) {
    return "nil";
  } else if ((al_eq(expr, true) && (xarEnvRmap(env).get("t") === null))) {
    return "true";
  } else if (numberp(expr)) {
    return xarGoIntLit(expr);
  } else if (f64p(expr)) {
    return xarGoF64Lit(expr);
  } else if (stringp(expr)) {
    return xarGoEscapeStr(expr);
  } else if (symbolp(expr)) {
    if (((xarEnvRmap(env).get(al_str(expr)) === null) && al_truthy(xarAdtZeroFieldInP(expr, env, stbl)))) {
      return (xarGoAdtVname(al_str(expr), env, stbl, xarEnvKw(env)) + "{}");
    } else {
      return xarGoEnvLookup(al_str(expr), env, stbl);
    }
  } else if (vecp(expr)) {
    return xarFmtDelim(
      "[]any{",
      "}",
      xarGoRenderExprList(xarVecToList(expr), env, stbl, null),
      "\t",
      true,
      96n
    );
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
export function xarGoPatOr(pats: unknown, scrut: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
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
export function xarGoPatList(pats: unknown, scrut: unknown, env: unknown, stbl: unknown): unknown {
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
export function xarGoPatVec(pats: unknown, idx: unknown, n: unknown, scrut: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((pats === null)) {
    const hdr = ("alIsVec(" + scrut + ") && (alLen(" + scrut + ") == " + al_str(n) + ")");
    return ("(" + stringJoin(cons(hdr, reverse(acc)), " && ") + ")");
  } else {
    return xarGoPatVec(tail(pats), al_wrap((idx + 1n)), n, scrut, env, stbl, cons(xarGoPatCond(head(pats), ("alAt(" + scrut + ", " + al_str(idx) + ")"), env, stbl), acc));
  }
}

/**
 * Check whether a Go scrutinee variable already has static struct type matching `sname` (either exact
 * `sname` or instantiated generic `sname[...]`), enabling direct field access on 1-variant structs.
 */
export function xarGoScrutIsStructP(scrut: unknown, sname: unknown, stbl: unknown): unknown {
  if ((stbl === null)) {
    return null;
  } else {
    const lt = stbl.get(("__go_ltype_" + scrut));
    return (
      stringp(lt)
        ? (
          al_equal(lt, sname)
            ? true
            : ((al_len(lt) > al_len(sname)) ? stringEqAt(lt, 0n, (sname + "[")) : null)
        )
        : null
    );
  }
}

/**
 * Check whether an ADT variant belongs to a single-variant same-name ADT emitted as a concrete Go struct
 * without a wrapper interface.
 */
export function xarGoSingleAdtP(hn: unknown, env: unknown, stbl: unknown): unknown {
  const [ak, _bk, _m, _tm] = xarResolveAdtVar(hn, env, stbl);
  return (
    al_bool((!(ak === null))) &&
    (al_bool((!(stbl === null))) && al_bool(stbl.has(("__go_single_" + ak))))
  );
}

/**
 * Compile struct or ADT pattern sub-patterns into Go field predicates, using direct field selection
 * when the scrutinee already has the concrete struct type and type assertions otherwise.
 */
export function xarGoPatStructFields(sname: unknown, direct: unknown, wrapAny: unknown, fields: unknown, args: unknown, scrut: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if (((fields === null) || (args === null))) {
    return reverse(acc);
  } else {
    const f = xarGoFieldName(al_str(head(fields)), xarGoStblKw(stbl));
    const facc = (al_truthy(direct) ? (scrut + "." + f) : (al_truthy(wrapAny) ? ("any(" + scrut + ").(" + sname + ")." + f) : (scrut + ".(" + sname + ")." + f)));
    const sub = xarGoPatCond(head(args), facc, env, stbl);
    return xarGoPatStructFields(sname, direct, wrapAny, tail(fields), tail(args), scrut, env, stbl, (al_equal(sub, "true") ? acc : cons(sub, acc)));
  }
}

/**
 * Resolve the Go struct/variant type name for a `match` pattern, applying any multi-variant rename
 * and propagating generic type arguments from the scrutinee's static Go type when available.
 */
export function xarGoPatStructName(hn: unknown, scrut: unknown, env: unknown, stbl: unknown, kw: unknown): unknown {
  const vname0 = xarGoAdtVname(hn, env, stbl, kw);
  const [ak, _bk, _m, _tm] = xarResolveAdtVar(hn, env, stbl);
  const adtTname = (((!(ak === null)) && (!(stbl === null))) ? stbl.get(("__go_vgeneric_" + ak)) : null);
  const lt = ((stbl === null) ? null : stbl.get(("__go_ltype_" + scrut)));
  const targs = (((!(adtTname === null)) && stringp(lt)) ? xarGoExtractTargs(lt, adtTname) : "");
  return (vname0 + targs);
}

/**
 * Compile a struct or ADT variant pattern into a zero-import Go type-assertion check (or direct match
 * when the scrutinee already holds a 1-variant concrete struct) conjoined with field predicates.
 */
export function xarGoPatStruct(hn: unknown, fields: unknown, args: unknown, scrut: unknown, env: unknown, stbl: unknown): unknown {
  const kw = xarGoStblKw(stbl);
  const sname = xarGoPatStructName(hn, scrut, env, stbl, kw);
  const isSingle = xarGoSingleAdtP(hn, env, stbl);
  const direct = (al_truthy(isSingle) ? xarGoScrutIsStructP(scrut, sname, stbl) : null);
  const hdr = (al_truthy(direct) ? "true" : (al_truthy(isSingle) ? ("func() bool { _, ok := any(" + scrut + ").(" + sname + "); return ok }()") : ("func() bool { _, ok := " + scrut + ".(" + sname + "); return ok }()")));
  const subs = xarGoPatStructFields(sname, direct, isSingle, fields, args, scrut, env, stbl, null);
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

/** Compile a quoted literal pattern into a Go `==` test for scalars/symbols or `alEqual` for compound values. */
export function xarGoPatQuoteEq(q: unknown, scrut: unknown): unknown {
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
export function xarGoPatCond(pat: unknown, scrut: unknown, env: unknown, stbl: unknown): unknown {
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
    const nm = al_str(pat);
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
    const hn = al_str(head(pat));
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
export function xarGoPatCollectListBinds(pats: unknown, access: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((pats === null)) {
    return acc;
  } else {
    return xarGoPatCollectListBinds(tail(pats), ("alTail(" + access + ")"), env, stbl, xarGoPatCollectBinds(head(pats), ("alHead(" + access + ")"), env, stbl, acc));
  }
}

/** Collect pattern variable bindings from a `(vec ...)` pattern using indexed `alAt(scrut, i)` accessors. */
export function xarGoPatCollectVecBinds(pats: unknown, idx: unknown, access: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((pats === null)) {
    return acc;
  } else {
    return xarGoPatCollectVecBinds(tail(pats), al_wrap((idx + 1n)), access, env, stbl, xarGoPatCollectBinds(head(pats), ("alAt(" + access + ", " + al_str(idx) + ")"), env, stbl, acc));
  }
}

/** Collect pattern variable bindings from struct or ADT pattern fields via Go field selectors. */
export function xarGoPatCollectStructBinds(sname: unknown, direct: unknown, wrapAny: unknown, fields: unknown, args: unknown, access: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if (((fields === null) || (args === null))) {
    return acc;
  } else {
    const f = xarGoFieldName(al_str(head(fields)), xarGoStblKw(stbl));
    const facc = (al_truthy(direct) ? (access + "." + f) : (al_truthy(wrapAny) ? ("any(" + access + ").(" + sname + ")." + f) : (access + ".(" + sname + ")." + f)));
    return xarGoPatCollectStructBinds(sname, direct, wrapAny, tail(fields), tail(args), access, env, stbl, xarGoPatCollectBinds(head(args), facc, env, stbl, acc));
  }
}

/** Walk a `match` pattern and accumulate `(var . access-expr)` pairs for every non-wildcard pattern variable. */
export function xarGoPatCollectBinds(pat: unknown, access: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat))) {
    return acc;
  } else if (symbolp(pat)) {
    const nm = al_str(pat);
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
    const hn = al_str(head(pat));
    const args = tail(pat);
    if ((al_equal(hn, "cons") && (xarProperListLen(args) === 2n))) {
      return xarGoPatCollectBinds(head(tail(args)), ("alTail(" + access + ")"), env, stbl, xarGoPatCollectBinds(head(args), ("alHead(" + access + ")"), env, stbl, acc));
    } else if (al_equal(hn, "list")) {
      return xarGoPatCollectListBinds(args, access, env, stbl, acc);
    } else if (al_equal(hn, "vec")) {
      return xarGoPatCollectVecBinds(args, 0n, access, env, stbl, acc);
    } else if (al_truthy(xarStblHasInP(hn, env, stbl))) {
      const sname = xarGoPatStructName(hn, access, env, stbl, xarGoStblKw(stbl));
      const isSingle = xarGoSingleAdtP(hn, env, stbl);
      const direct = (al_truthy(isSingle) ? xarGoScrutIsStructP(access, sname, stbl) : null);
      return xarGoPatCollectStructBinds(sname, direct, isSingle, xarStblGetFieldsIn(hn, env, stbl), args, access, env, stbl, acc);
    } else {
      return acc;
    }
  } else {
    return acc;
  }
}

/** Collect struct sub-field predicates directly from a bound typed variable SV instead of repeating type assertions. */
export function xarGoPatStructFieldsDirect(fields: unknown, args: unknown, sv: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if (((fields === null) || (args === null))) {
    return reverse(acc);
  } else {
    const f = xarGoFieldName(al_str(head(fields)), xarGoStblKw(stbl));
    const sub = xarGoPatCond(head(args), (sv + "." + f), env, stbl);
    return xarGoPatStructFieldsDirect(tail(fields), tail(args), sv, env, stbl, (al_equal(sub, "true") ? acc : cons(sub, acc)));
  }
}

/** Collect pattern variable bindings directly from a bound typed variable SV instead of repeating type assertions. */
export function xarGoPatCollectStructBindsDirect(fields: unknown, args: unknown, sv: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if (((fields === null) || (args === null))) {
    return acc;
  } else {
    const f = xarGoFieldName(al_str(head(fields)), xarGoStblKw(stbl));
    const facc = (sv + "." + f);
    return xarGoPatCollectStructBindsDirect(tail(fields), tail(args), sv, env, stbl, xarGoPatCollectBinds(head(args), facc, env, stbl, acc));
  }
}

/**
 * Detect whether PAT is a direct struct or ADT variant pattern, returning
 * `(values t sname fields pargs is-single direct)` with generic/multi-variant resolution.
 */
export function xarGoMatchStructPatInfo(pat: unknown, scrut: unknown, env: unknown, stbl: unknown): unknown {
  const kw = xarGoStblKw(stbl);
  if ((symbolp(pat) && al_truthy(xarAdtZeroFieldInP(pat, env, stbl)))) {
    const hn = al_str(pat);
    const sname = xarGoPatStructName(hn, scrut, env, stbl, kw);
    const isSingle = xarGoSingleAdtP(hn, env, stbl);
    const direct = (al_truthy(isSingle) ? xarGoScrutIsStructP(scrut, sname, stbl) : null);
    return [true, sname, null, null, isSingle, direct];
  } else if ((pairp(pat) && symbolp(head(pat)) && al_truthy(xarStblHasInP(al_str(head(pat)), env, stbl)))) {
    const hn = al_str(head(pat));
    const sname = xarGoPatStructName(hn, scrut, env, stbl, kw);
    const isSingle = xarGoSingleAdtP(hn, env, stbl);
    const direct = (al_truthy(isSingle) ? xarGoScrutIsStructP(scrut, sname, stbl) : null);
    return [true, sname, xarStblGetFieldsIn(hn, env, stbl), tail(pat), isSingle, direct];
  } else {
    return [null, null, null, null, null, null];
  }
}

/**
 * Emit Go `:=` (or `_ =`) binding statements for collected pattern variables (with `_ = nm` so unused
 * pattern binders never fail `go vet`) and return the extended lexical scope.
 */
export function xarGoEmitPatBinds(bnds: unknown, lvl: unknown, env: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return [env, bytesConcat(reverse(acc))];
  } else {
    const sym_2 = head(head(bnds));
    const aexpr = tail(head(bnds));
    const pad = xarGoIndent(lvl);
    const a2 = xarIndentCont(aexpr, pad);
    const [nm, env2] = xarGoEnvAllocWild(sym_2, env);
    const line = (
      al_equal(nm, "_")
        ? (pad + "_ = " + a2 + "\n")
        : (pad + nm + " := " + a2 + "\n" + pad + "_ = " + nm + "\n")
    );
    return xarGoEmitPatBinds(tail(bnds), lvl, env2, cons(line, acc));
  }
}

/**
 * Build typed local `:=` binding statements (with `_ = nm` guards against unused-var errors) for
 * a zero-arg Go `:when` guard IIFE so bound pattern fields keep their static Go types.
 */
export function xarGoGuardBindStmts(bnds: unknown, env2: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return stringJoin(reverse(acc), "; ");
  } else {
    const b = head(bnds);
    const nm = xarGoEnvLookup(al_str(head(b)), env2, null);
    const ax = tail(b);
    const stmt = (al_equal(nm, "_") ? ("_ = " + ax) : (nm + " := " + ax + "; _ = " + nm));
    return xarGoGuardBindStmts(tail(bnds), env2, cons(stmt, acc));
  }
}

/**
 * Render a `:when` match guard in Go, wrapping it in a zero-arg `func() bool { ... }()` IIFE when
 * pattern variables are in scope so Go preserves concrete inferred field types.
 */
export function xarGoRenderGuardWithBinds(guard: unknown, bnds: unknown, env2: unknown, stbl: unknown): unknown {
  const gstr = xarGoRenderCond(guard, env2, stbl);
  if ((bnds === null)) {
    return gstr;
  } else {
    return ("func() bool { " + xarGoGuardBindStmts(bnds, env2, null) + "; return " + gstr + " }()");
  }
}

/**
 * Emit a fallback return statement for empty/non-exhaustive Go value paths (`return nil` for `any`,
 * `panic("non-exhaustive")` for concrete typed functions where `nil` is not assignable).
 */
export function xarGoEmitNilFallback(mode: unknown, lvl: unknown, multiRet: unknown): unknown {
  if (al_equal(mode, "void")) {
    return "";
  } else if (al_equal(mode, "ret-typed")) {
    return (xarGoIndent(lvl) + "panic(\"non-exhaustive\")\n");
  } else {
    return xarGoEmitRetStr("nil", mode, lvl, multiRet);
  }
}

/**
 * Emit Go `if`/`else if` arms for expanded alternatives of a guarded `(or ...)` pattern in return
 * mode, negating prior alternative predicates before falling through to remaining clauses.
 */
export function xarGoRenderRetMatchOrGuarded(scrut: unknown, alts: unknown, guard: unknown, body: unknown, rem: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, first: unknown, isAdt: unknown, multiRet: unknown, prevConds: unknown, acc: unknown): unknown {
  if ((alts === null)) {
    const acc2 = (al_truthy(first) ? acc : cons((xarGoIndent(lvl) + "}\n"), acc));
    return xarGoRenderRetMatchClauses(scrut, rem, mode, lvl, env, stbl, isAdt, multiRet, acc2);
  } else {
    const pat = head(alts);
    const isWild = (al_eq(pat, sym("_")) ? true : (al_truthy(isAdt) ? al_eq(pat, true) : null));
    const condBase = (al_truthy(isWild) ? "true" : xarGoPatCond(pat, scrut, env, stbl));
    const baseTrue = al_equal(condBase, "true");
    const pad = xarGoIndent(lvl);
    const bnds = (al_truthy(isWild) ? null : reverse(xarGoPatCollectBinds(pat, scrut, env, stbl, null)));
    const [env2, bndS] = xarGoEmitPatBinds(bnds, al_wrap((lvl + 1n)), env, null);
    const gstr = xarGoRenderGuardWithBinds(guard, bnds, env2, stbl);
    const c1 = (al_truthy(baseTrue) ? gstr : (condBase + " && " + gstr));
    const condS = xarIndentCont(xarPrependPrevNegs(prevConds, c1, "go"), pad);
    const bstr = xarGoRenderStmts(body, mode, al_wrap((lvl + 1n)), env2, stbl, multiRet, null);
    const hdr = (pad + (al_truthy(first) ? "if " : "} else if ") + condS + " {\n");
    return xarGoRenderRetMatchOrGuarded(scrut, tail(alts), guard, body, rem, mode, lvl, env, stbl, null, isAdt, multiRet, cons(condBase, prevConds), cons(bstr, cons(bndS, cons(hdr, acc))));
  }
}

/**
 * Emit sequential return-mode Go `if` blocks for Alien `match` clauses using native `if v, ok := scrut.(T); ok`
 * checks, concrete 1-variant direct struct access, and `(or ...)` binding expansion.
 */
export function xarGoRenderRetMatchClauses(scrut: unknown, clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, isAdt: unknown, multiRet: unknown, acc: unknown): unknown {
  if ((clauses === null)) {
    return bytesConcat(reverse(cons(xarGoEmitNilFallback(mode, lvl, multiRet), acc)));
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarGoRenderRetMatchClauses(scrut, rem, mode, lvl, env, stbl, isAdt, multiRet, acc);
    } else {
      const [pat, hasG, guard, rawBody] = xarSplitMatchClause(cl);
      const body = ((rawBody === null) ? [null] : rawBody);
      if (al_truthy(xarPatHasOrBindsInP(pat, env, stbl))) {
        const alts = xarPatExpandOrsIn(pat, env, stbl);
        if (al_truthy(hasG)) {
          return xarGoRenderRetMatchOrGuarded(scrut, alts, guard, body, rem, mode, lvl, env, stbl, true, isAdt, multiRet, null, acc);
        } else {
          return xarGoRenderRetMatchClauses(scrut, xarOrPlainClauses(alts, body, rem), mode, lvl, env, stbl, isAdt, multiRet, acc);
        }
      } else {
        const isWild = (al_eq(pat, sym("_")) ? true : (al_truthy(isAdt) ? al_eq(pat, true) : null));
        const pad = xarGoIndent(lvl);
        const pad1 = xarGoIndent(al_wrap((lvl + 1n)));
        const [isSp, sname, fields, pargs, isSingle, direct] = (
  al_truthy(isWild)
    ? [null, null, null, null, null, null]
    : xarGoMatchStructPatInfo(pat, scrut, env, stbl)
);
        if (al_truthy(isSp)) {
          if (al_truthy(direct)) {
            const subConds = xarGoPatStructFieldsDirect(fields, pargs, scrut, env, stbl, null);
            const bnds = reverse(xarGoPatCollectStructBindsDirect(fields, pargs, scrut, env, stbl, null));
            if (((subConds === null) && (!al_truthy(hasG)))) {
              const [env2, bs0] = xarGoEmitPatBinds(bnds, lvl, env, null);
              const b0 = xarGoRenderStmts(body, mode, lvl, env2, stbl, multiRet, null);
              return bytesConcat(reverse(cons(b0, cons(bs0, acc))));
            } else if ((subConds === null)) {
              const [env2, bndS] = xarGoEmitPatBinds(bnds, al_wrap((lvl + 1n)), env, null);
              const gstr = xarIndentCont(xarGoRenderCond(guard, env2, stbl), pad1);
              const bstr = xarGoRenderStmts(body, mode, al_wrap((lvl + 2n)), env2, stbl, multiRet, null);
              const blk = (pad + "{\n" + bndS + pad1 + "if " + gstr + " {\n" + bstr + pad1 + "}\n" + pad + "}\n");
              return xarGoRenderRetMatchClauses(scrut, rem, mode, lvl, env, stbl, isAdt, multiRet, cons(blk, acc));
            } else {
              const subC = ((tail(subConds) === null) ? head(subConds) : xarFmtBinChain(subConds, "&&", "\t", 92n));
              const [env2, bndS] = xarGoEmitPatBinds(bnds, al_wrap((lvl + 1n)), env, null);
              const inner = (
                al_truthy(hasG)
                  ? (() => {
                    const gstr = xarIndentCont(xarGoRenderCond(guard, env2, stbl), pad1);
                    const bstr = xarGoRenderStmts(body, mode, al_wrap((lvl + 2n)), env2, stbl, multiRet, null);
                    return (bndS + pad1 + "if " + gstr + " {\n" + bstr + pad1 + "}\n");
                  })()
                  : (bndS + xarGoRenderStmts(body, mode, al_wrap((lvl + 1n)), env2, stbl, multiRet, null))
              );
              const blk = (pad + "if " + xarIndentCont(subC, pad) + " {\n" + inner + pad + "}\n");
              return xarGoRenderRetMatchClauses(scrut, rem, mode, lvl, env, stbl, isAdt, multiRet, cons(blk, acc));
            }
          } else {
            const assertExpr = (al_truthy(isSingle) ? ("any(" + scrut + ").(" + sname + ")") : (scrut + ".(" + sname + ")"));
            const [sv, envS] = xarGoEnvAlloc(sym("__xar_v"), env);
            const subConds = xarGoPatStructFieldsDirect(fields, pargs, sv, env, stbl, null);
            const bnds = reverse(xarGoPatCollectStructBindsDirect(fields, pargs, sv, env, stbl, null));
            if (((subConds === null) && (bnds === null))) {
              const inner = (
                al_truthy(hasG)
                  ? (() => {
                    const gstr = xarIndentCont(xarGoRenderCond(guard, env, stbl), pad1);
                    const bstr = xarGoRenderStmts(body, mode, al_wrap((lvl + 2n)), env, stbl, multiRet, null);
                    return (pad1 + "if " + gstr + " {\n" + bstr + pad1 + "}\n");
                  })()
                  : xarGoRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, multiRet, null)
              );
              const blk = (pad + "if _, ok := " + assertExpr + "; ok {\n" + inner + pad + "}\n");
              return xarGoRenderRetMatchClauses(scrut, rem, mode, lvl, env, stbl, isAdt, multiRet, cons(blk, acc));
            } else if ((subConds === null)) {
              const [env2, bndS] = xarGoEmitPatBinds(bnds, al_wrap((lvl + 1n)), envS, null);
              const inner = (
                al_truthy(hasG)
                  ? (() => {
                    const gstr = xarIndentCont(xarGoRenderCond(guard, env2, stbl), pad1);
                    const bstr = xarGoRenderStmts(body, mode, al_wrap((lvl + 2n)), env2, stbl, multiRet, null);
                    return (bndS + pad1 + "if " + gstr + " {\n" + bstr + pad1 + "}\n");
                  })()
                  : (bndS + xarGoRenderStmts(body, mode, al_wrap((lvl + 1n)), env2, stbl, multiRet, null))
              );
              const blk = (pad + "if " + sv + ", ok := " + assertExpr + "; ok {\n" + inner + pad + "}\n");
              return xarGoRenderRetMatchClauses(scrut, rem, mode, lvl, env, stbl, isAdt, multiRet, cons(blk, acc));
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
                    const bstr = xarGoRenderStmts(body, mode, al_wrap((lvl + 3n)), env2, stbl, multiRet, null);
                    return (bndS + pad2 + "if " + gstr + " {\n" + bstr + pad2 + "}\n");
                  })()
                  : (bndS + xarGoRenderStmts(body, mode, al_wrap((lvl + 2n)), env2, stbl, multiRet, null))
              );
              const blk = (pad + "if " + svLhs + ", ok := " + assertExpr + "; ok {\n" + pad1 + "if " + xarIndentCont(subC, pad1) + " {\n" + inner2 + pad1 + "}\n" + pad + "}\n");
              return xarGoRenderRetMatchClauses(scrut, rem, mode, lvl, env, stbl, isAdt, multiRet, cons(blk, acc));
            }
          }
        } else {
          const condBase = (al_truthy(isWild) ? "true" : xarGoPatCond(pat, scrut, env, stbl));
          const baseTrue = al_equal(condBase, "true");
          const isElse = ((!al_truthy(hasG)) ? baseTrue : null);
          const bnds = (al_truthy(isWild) ? null : reverse(xarGoPatCollectBinds(pat, scrut, env, stbl, null)));
          if (al_truthy(isElse)) {
            const [env2, bs0] = xarGoEmitPatBinds(bnds, lvl, env, null);
            const b0 = xarGoRenderStmts(body, mode, lvl, env2, stbl, multiRet, null);
            return bytesConcat(reverse(cons(b0, cons(bs0, acc))));
          } else if ((al_truthy(baseTrue) && al_truthy(hasG))) {
            if ((bnds === null)) {
              const gstr = xarIndentCont(xarGoRenderCond(guard, env, stbl), pad);
              const bstr = xarGoRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, multiRet, null);
              const blk = (pad + "if " + gstr + " {\n" + bstr + pad + "}\n");
              return xarGoRenderRetMatchClauses(scrut, rem, mode, lvl, env, stbl, isAdt, multiRet, cons(blk, acc));
            } else {
              const [env2, bndS] = xarGoEmitPatBinds(bnds, al_wrap((lvl + 1n)), env, null);
              const gstr = xarIndentCont(xarGoRenderCond(guard, env2, stbl), pad1);
              const bstr = xarGoRenderStmts(body, mode, al_wrap((lvl + 2n)), env2, stbl, multiRet, null);
              const blk = (pad + "{\n" + bndS + pad1 + "if " + gstr + " {\n" + bstr + pad1 + "}\n" + pad + "}\n");
              return xarGoRenderRetMatchClauses(scrut, rem, mode, lvl, env, stbl, isAdt, multiRet, cons(blk, acc));
            }
          } else {
            const [env2, bndS] = xarGoEmitPatBinds(bnds, al_wrap((lvl + 1n)), env, null);
            const inner = (
              al_truthy(hasG)
                ? (() => {
                  const gstr = xarIndentCont(xarGoRenderCond(guard, env2, stbl), pad1);
                  const bstr = xarGoRenderStmts(body, mode, al_wrap((lvl + 2n)), env2, stbl, multiRet, null);
                  return (bndS + pad1 + "if " + gstr + " {\n" + bstr + pad1 + "}\n");
                })()
                : (bndS + xarGoRenderStmts(body, mode, al_wrap((lvl + 1n)), env2, stbl, multiRet, null))
            );
            const blk = (pad + "if " + xarIndentCont(condBase, pad) + " {\n" + inner + pad + "}\n");
            return xarGoRenderRetMatchClauses(scrut, rem, mode, lvl, env, stbl, isAdt, multiRet, cons(blk, acc));
          }
        }
      }
    }
  }
}

/**
 * Emit Go `if`/`else if` arms for expanded alternatives of a guarded `(or ...)` pattern that binds
 * variables in void/if-chain mode, negating prior alternative predicates so the first match owns the guard.
 */
export function xarGoRenderMatchOrGuarded(scrut: unknown, alts: unknown, guard: unknown, body: unknown, rem: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, first: unknown, isAdt: unknown, multiRet: unknown, prevConds: unknown, acc: unknown): unknown {
  if ((alts === null)) {
    return xarGoRenderMatchClauses(scrut, rem, mode, lvl, env, stbl, first, isAdt, multiRet, acc);
  } else {
    const pat = head(alts);
    const isWild = (al_eq(pat, sym("_")) ? true : (al_truthy(isAdt) ? al_eq(pat, true) : null));
    const condBase = (al_truthy(isWild) ? "true" : xarGoPatCond(pat, scrut, env, stbl));
    const baseTrue = al_equal(condBase, "true");
    const pad = xarGoIndent(lvl);
    const bnds = (al_truthy(isWild) ? null : reverse(xarGoPatCollectBinds(pat, scrut, env, stbl, null)));
    const [env2, bndS] = xarGoEmitPatBinds(bnds, al_wrap((lvl + 1n)), env, null);
    const gstr = xarGoRenderGuardWithBinds(guard, bnds, env2, stbl);
    const c1 = (al_truthy(baseTrue) ? gstr : (condBase + " && " + gstr));
    const condS = xarIndentCont(xarPrependPrevNegs(prevConds, c1, "go"), pad);
    const bstr = xarGoRenderStmts(body, mode, al_wrap((lvl + 1n)), env2, stbl, multiRet, null);
    const hdr = (pad + (al_truthy(first) ? "if " : "} else if ") + condS + " {\n");
    return xarGoRenderMatchOrGuarded(scrut, tail(alts), guard, body, rem, mode, lvl, env, stbl, null, isAdt, multiRet, cons(condBase, prevConds), cons(bstr, cons(bndS, cons(hdr, acc))));
  }
}

/**
 * Emit an `if` / `else if` / `else` chain (or sequential `if` blocks in return mode) for Alien `match`
 * clauses with pattern predicates, bindings, `(or ...)` binding expansion, and `:when` guards.
 */
export function xarGoRenderMatchClauses(scrut: unknown, clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, first: unknown, isAdt: unknown, multiRet: unknown, acc: unknown): unknown {
  if ((al_truthy(first) && (acc === null) && (!(al_equal(mode, "void"))))) {
    return xarGoRenderRetMatchClauses(scrut, clauses, mode, lvl, env, stbl, isAdt, multiRet, null);
  } else if ((clauses === null)) {
    if ((!(al_equal(mode, "void")))) {
      const pad = xarGoIndent(lvl);
      const retNil = (
        al_truthy(first)
          ? xarGoEmitNilFallback(mode, lvl, multiRet)
          : (pad + "} else {\n" + xarGoEmitNilFallback(mode, al_wrap((lvl + 1n)), multiRet) + pad + "}\n")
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
      if (al_truthy(xarPatHasOrBindsInP(pat, env, stbl))) {
        const alts = xarPatExpandOrsIn(pat, env, stbl);
        if (al_truthy(hasG)) {
          return xarGoRenderMatchOrGuarded(scrut, alts, guard, body, rem, mode, lvl, env, stbl, first, isAdt, multiRet, null, acc);
        } else {
          return xarGoRenderMatchClauses(scrut, xarOrPlainClauses(alts, body, rem), mode, lvl, env, stbl, first, isAdt, multiRet, acc);
        }
      } else {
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
}

/** True when S is a simple call expression safe as a bare void Go statement (no leading parens/ops). */
export function xarGoCallStmtP(s: unknown): unknown {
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
export function xarGoEmitRetStr(s: unknown, mode: unknown, lvl: unknown, _multiRet: unknown): unknown {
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

/** Emit a fallback return statement for empty return-mode blocks, or empty text in void mode. */
export function xarGoEmitPass(mode: unknown, lvl: unknown, multiRet: unknown): unknown {
  return xarGoEmitNilFallback(mode, lvl, multiRet);
}

/** Format a single Go local binding as `_ =`, typed `var`, or short `:=` declaration with optional `// !unique` marker. */
export function xarGoEmitLetLine(nm: unknown, rstr: unknown, tyS: unknown, isU: unknown, pad: unknown): unknown {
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
export function xarGoLetPrepLoop(bnds: unknown, outerEnv: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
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
export function xarGoEmitLetBnds(pbnds: unknown, lvl: unknown, acc: unknown): unknown {
  if ((pbnds === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const b = head(pbnds);
    const line = xarGoEmitLetLine(al_at(b, 0n), al_at(b, 1n), al_at(b, 2n), al_at(b, 3n), xarGoIndent(lvl));
    return xarGoEmitLetBnds(tail(pbnds), lvl, cons(line, acc));
  }
}

/** Emit sequential `let*` bindings in Go, extending the lexical scope after each binding so later RHS forms see earlier names. */
export function xarGoLetstarEmitLoop(bnds: unknown, lvl: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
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
export function xarGoMvletBindLoop(vars: unknown, env: unknown, acc: unknown, hasNonwild: unknown): unknown {
  if ((vars === null)) {
    return [reverse(acc), env, hasNonwild];
  } else {
    const [sym_2, _ht, _ty] = xarSplitLetLhs(head(vars));
    const [nm, env2] = xarGoEnvAllocWild(sym_2, env);
    return xarGoMvletBindLoop(tail(vars), env2, cons(nm, acc), (al_truthy(hasNonwild) ? hasNonwild : al_bool((!(al_equal(nm, "_"))))));
  }
}

/** Emit a Go multi-value destructuring assignment for `mv-let`/`bind`, unpacking direct `(values ...)` producers cleanly. */
export function xarGoEmitMvlet(vars: unknown, prod: unknown, lvl: unknown, env: unknown, stbl: unknown): unknown {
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
export function xarGoRenderIfChain(tst: unknown, thn: unknown, els: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, isFirst: unknown, multiRet: unknown, acc: unknown): unknown {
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
  } else if (((els === null) && al_equal(mode, "ret-typed"))) {
    const ehdr = (pad + "} else {\n");
    return bytesConcat(
      reverse(
        cons(
          (pad + "}\n"),
          cons(xarGoEmitNilFallback(mode, al_wrap((lvl + 1n)), multiRet), cons(ehdr, acc1))
        )
      )
    );
  } else {
    const ehdr = (pad + "} else {\n");
    const elsS = xarGoRenderStmts([els], mode, al_wrap((lvl + 1n)), env, stbl, multiRet, null);
    return bytesConcat(reverse(cons((pad + "}\n"), cons(elsS, cons(ehdr, acc1)))));
  }
}

/** Render `(cond ...)` clauses as Go `if` / `else if` / `else` statements, preserving single-eval test-only clauses. */
export function xarGoRenderCondChain(clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, isFirst: unknown, multiRet: unknown, acc: unknown): unknown {
  if ((clauses === null)) {
    if ((!(al_equal(mode, "void")))) {
      const pad = xarGoIndent(lvl);
      const tail_2 = (
        al_truthy(isFirst)
          ? xarGoEmitNilFallback(mode, lvl, multiRet)
          : (pad + "} else {\n" + xarGoEmitNilFallback(mode, al_wrap((lvl + 1n)), multiRet) + pad + "}\n")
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
        (al_eq(tst, true) && al_bool((xarEnvRmap(env).get("t") === null))) ||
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
export function xarGoSwitchKeysList(ks: unknown, acc: unknown): unknown {
  if ((!pairp(ks))) {
    return stringJoin(reverse(acc), ", ");
  } else {
    return xarGoSwitchKeysList(tail(ks), cons(xarGoRenderQuote(head(ks)), acc));
  }
}

/** Emit Go `switch` `case`/`default` arms, dropping unreachable clauses after the first `t`/`else` default and filling missing returns. */
export function xarGoRenderSwitchClauses(clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, hasDef: unknown, multiRet: unknown, acc: unknown): unknown {
  if ((clauses === null)) {
    const acc2 = (
      ((!al_truthy(hasDef)) && (!(al_equal(mode, "void"))))
        ? cons(
          (xarGoIndent(lvl) + "default:\n" + xarGoEmitNilFallback(mode, al_wrap((lvl + 1n)), multiRet)),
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
export function xarGoRenderCaseStmt(key: unknown, clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, multiRet: unknown): unknown {
  const pad = xarGoIndent(lvl);
  const kstr = xarIndentCont(xarGoRenderExpr(key, env, stbl), pad);
  const [kv, env2] = xarGoEnvAlloc(sym("__xar_case_k"), env);
  return (pad + kv + " := " + kstr + "\n" + pad + "switch " + kv + " {\n" + xarGoRenderSwitchClauses(clauses, mode, lvl, env2, stbl, null, multiRet, null) + pad + "}\n");
}

/**
 * Render `(match ...)` in Go by binding the scrutinee once (widening direct ADT constructor
 * literals to `any` so Go type assertions stay valid), propagating any known local struct type,
 * and emitting the clause `if`/`else if` chain.
 */
export function xarGoRenderMatchStmt(scrut: unknown, clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, multiRet: unknown): unknown {
  const pad = xarGoIndent(lvl);
  const sstr = xarIndentCont(xarGoRenderExpr(scrut, env, stbl), pad);
  const isAdt = xarMatchAdtInP(clauses, env, stbl);
  const isAdtLit = al_or(
    (
      pairp(scrut)
        ? (symbolp(head(scrut)) ? xarAdtCtorHeadP(al_str(head(scrut)), env, stbl) : null)
        : null
    ),
    () => (
      symbolp(scrut)
        ? ((xarEnvRmap(env).get(al_str(scrut)) === null) ? xarAdtZeroFieldInP(scrut, env, stbl) : null)
        : null
    )
  );
  const [mv, env2] = xarGoEnvAlloc(sym("__xar_m"), env);
  const slt = ((symbolp(scrut) && (!(stbl === null))) ? stbl.get(("__go_ltype_" + sstr)) : null);
  const stbl2 = (stringp(slt) ? mapPut(stbl, ("__go_ltype_" + mv), slt) : stbl);
  const mstr = xarGoRenderMatchClauses(mv, clauses, mode, lvl, env2, stbl2, true, isAdt, multiRet, null);
  const bindS = ((!(al_truthy(xarStrContainsP(mstr, mv)))) ? (pad + "_ = " + sstr + "\n") : (al_truthy(isAdtLit) ? (pad + "var " + mv + " any = " + sstr + "\n") : (pad + mv + " := " + sstr + "\n")));
  return (bindS + mstr);
}

/** Render `(recv-match ...)` in Go using `alRecv()` or `alRecvTimeout(...)` with timeout and message-matching branches. */
export function xarGoRenderRecvMatchStmt(clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, multiRet: unknown): unknown {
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

/**
 * Render a sequence of Alien body forms into Go statements in either `ret` or `void` mode, wrapping
 * non-tail binding blocks in `{ ... }` so sequential `let`/`let*` bindings never redeclare Go locals.
 */
export function xarGoRenderStmts(stmts: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, multiRet: unknown, acc: unknown): unknown {
  if ((stmts === null)) {
    return bytesConcat(reverse(cons(xarGoEmitPass(mode, lvl, multiRet), acc)));
  } else {
    const cur = head(stmts);
    const rem = tail(stmts);
    if (pairp(rem)) {
      const s1 = (
        al_truthy(xarStmtNeedsBlockP(cur, true))
          ? (() => {
            const pad = xarGoIndent(lvl);
            return (pad + "{\n" + xarGoRenderStmts([cur], "void", al_wrap((lvl + 1n)), env, stbl, null, null) + pad + "}\n");
          })()
          : xarGoRenderStmts([cur], "void", lvl, env, stbl, null, null)
      );
      return xarGoRenderStmts(rem, mode, lvl, env, stbl, multiRet, cons(s1, acc));
    } else if ((pairp(cur) && symbolp(head(cur)))) {
      const hn = al_str(head(cur));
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
        const vnm = xarGoEnvLookup(al_str(head(args)), env, stbl);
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
        const stblAny = ((stbl === null) ? null : mapPut(stbl, "__go_cur_ret_ty", null));
        const bstr = xarGoRenderStmts(cbody, "ret", al_wrap((lvl + 1n)), env, stblAny, null, null);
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
        const estr = (al_equal(mode, "void") ? xarGoRenderExpr(cur, env, stbl) : xarGoRenderRetExpr(cur, env, stbl));
        return bytesConcat(reverse(cons(xarGoEmitRetStr(estr, mode, lvl, multiRet), acc)));
      }
    } else {
      const estr = (al_equal(mode, "void") ? xarGoRenderExpr(cur, env, stbl) : xarGoRenderRetExpr(cur, env, stbl));
      return bytesConcat(reverse(cons(xarGoEmitRetStr(estr, mode, lvl, multiRet), acc)));
    }
  }
}

/**
 * Bind function or lambda parameters into Go scope, collecting Go types, `&rest`/dotted
 * variadic flags, refinements, and `!unique` notes.
 */
export function xarGoBindParamsLoop(ps: unknown, isMacro: unknown, env: unknown, stbl: unknown, accN: unknown, accT: unknown, accP: unknown, accU: unknown): unknown {
  const kw = xarEnvKw(env);
  if ((ps === null)) {
    return [reverse(accN), reverse(accT), null, reverse(accP), reverse(accU), env];
  } else if ((pairp(ps) && symbolp(head(ps)) && al_equal(stringDowncase(al_str(head(ps))), "&rest"))) {
    if (pairp(tail(ps))) {
      const [sym_2, hasTy, ty, hasPred, pred] = xarSplitTypedParam(head(tail(ps)));
      const [nm, env2] = xarGoEnvAllocWild(sym_2, env);
      const tys = (al_truthy(hasTy) ? xarGoRenderType(xarRestElemTy(ty, env, stbl), kw, env, stbl) : "any");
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
        ? cons((nm + ": " + al_str(ty)), accU)
        : accU
    );
    return xarGoBindParamsLoop(tail(ps), isMacro, env2, stbl, cons(nm, accN), cons(tys, accT), naccP, naccU);
  } else if (symbolp(ps)) {
    const [nm, env2] = xarGoEnvAllocWild(ps, env);
    return [reverse(cons(nm, accN)), reverse(cons("any", accT)), isMacro, reverse(accP), reverse(accU), env2];
  } else {
    return [reverse(accN), reverse(accT), null, reverse(accP), reverse(accU), env];
  }
}

/**
 * Bind a parameter list in a fresh local used-set and merge those few param names into `top-used`
 * (O(|params|) instead of O(|globals|), honoring `&rest` only when `is-macro` is true).
 */
export function xarGoBindParams(params: unknown, isMacro: unknown, env0: unknown, stbl: unknown): unknown {
  const topUsed = xarEnvUsed(env0);
  const paramEnv0 = xarEnvWithUsed(env0, new Map());
  const [pnames, ptypes, hasRest, preqs, uniqPs, env1Raw] = xarGoBindParamsLoop(params, isMacro, paramEnv0, stbl, null, null, null, null);
  const env1 = xarEnvWithUsed(env1Raw, xarMergeUsedLoop(mapKeys(xarEnvUsed(env1Raw)), topUsed));
  return [pnames, ptypes, hasRest, preqs, uniqPs, env1];
}

/**
 * Record rendered Go parameter types in the function-local symbol table so `match` can recognize
 * concrete 1-variant struct scrutinees.
 */
export function xarGoRecordParamTypes(pnames: unknown, ptypes: unknown, stbl: unknown): unknown {
  if (((pnames === null) || (ptypes === null))) {
    return stbl;
  } else {
    const nm = head(pnames);
    const ty = head(ptypes);
    return xarGoRecordParamTypes(tail(pnames), tail(ptypes), ((stringp(ty) && (!(al_equal(ty, "any")))) ? mapPut(stbl, ("__go_ltype_" + nm), ty) : stbl));
  }
}

/** Format bound parameter names and Go types into a parameter list, emitting `...T` for variadic `&rest` parameters. */
export function xarGoFmtParams(pnames: unknown, ptypes: unknown, hasRest: unknown, acc: unknown): unknown {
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
export function xarGoRenderContractAsserts(exprs: unknown, kind: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((exprs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const es = xarGoRenderCond(head(exprs), env, stbl);
    const line = ("\talAssert(" + es + ", \"" + kind + "\")\n");
    return xarGoRenderContractAsserts(tail(exprs), kind, env, stbl, cons(line, acc));
  }
}

/** Emit Go `// kind: expr` comments for `decreases` measures or multi-return `ensures` contracts. */
export function xarGoRenderContractComments(exprs: unknown, kind: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((exprs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const es = xarSanitizeComment(xarGoRenderExpr(head(exprs), env, stbl), null);
    const line = ("\t// " + kind + ": " + es + "\n");
    return xarGoRenderContractComments(tail(exprs), kind, env, stbl, cons(line, acc));
  }
}

/** Render a top-level or module `def`/`defun`/`def-`/`defmacro` as a Go `func` (with optional generic type params) or `var` constant. */
export function xarGoRenderDefunEnv(form: unknown, kindTag: unknown, env0: unknown, stbl: unknown): unknown {
  const [_fnSym, fnRaw, tparams0] = xarSplitFnHdr(head(tail(form)));
  const [tparams, evars] = xarPartitionTparams(tparams0);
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
  const bounds = xarTparamBounds(tparams, xarHdrConstraints(head(tail(form))), null);
  const tdecl = (
    al_truthy(xarAnyBoundsP(bounds))
      ? xarGoTparamsDeclB(tvars, bounds, stbl, kw, null)
      : xarGoFmtTparamsDecl(tvars, null)
  );
  const evset = ((evars === null) ? null : xarTparamStrsToSet(evars, new Map()));
  const stblTp = xarStblWithEvset(xarStblWithTpset(stbl, tpset), evset);
  if ((!((params === null) || pairp(params) || symbolp(params)))) {
    return ("var " + fnName + " = " + xarGoRenderExpr(params, env0, stbl) + "\n\n");
  } else {
    const [hasRet, rawRet, hasCap, capSpec, reqs0, ens0, decs, body] = xarSplitDefunPartsEv(rest, evset);
    const [retTyExpr, hasRpred, rpred] = (
  al_truthy(hasRet)
    ? xarSplitRetRefinementTp(rawRet, stblTp, tpset, modCtx)
    : [null, null, null]
);
    const [pnames, ptypes, hasRest, paramReqs, uniqPs, env1] = xarGoBindParams(params, al_equal(kindTag, "macro"), env0, stblTp);
    const stblFn = xarGoRecordParamTypes(pnames, ptypes, stblTp);
    const reqs = xarAppendFast(paramReqs, reqs0);
    const ens = (al_truthy(hasRpred) ? cons(rpred, ens0) : ens0);
    const inferredMv = (al_truthy(hasRet) ? 0n : xarGoBodyValuesArity(body));
    const multiRet = al_or(
      (al_truthy(hasRet) ? xarGoMultiRetTyP(retTyExpr) : null),
      () => al_bool((inferredMv >= 2n))
    );
    const retAnn = (al_truthy(hasRet) ? xarGoRenderRetTypeTp(retTyExpr, kw, env1, stblFn, tpset) : ((inferredMv >= 2n) ? xarGoAnyTuple(inferredMv, null) : "any"));
    const retMode = ((al_equal(retAnn, "any") || (al_len(retAnn) === 0n)) ? "ret" : "ret-typed");
    const stblBody = (
      (al_equal(retMode, "ret-typed") && (!al_truthy(multiRet)))
        ? mapPut(stblFn, "__go_cur_ret_ty", retAnn)
        : mapPut(stblFn, "__go_cur_ret_ty", null)
    );
    const retSp = ((al_len(retAnn) === 0n) ? "" : (" " + retAnn));
    const uniqAll = (
      (al_truthy(hasRet) && al_truthy(xarTyIsUniqueP(retTyExpr)))
        ? xarAppendFast(uniqPs, [("-> " + al_str(retTyExpr))])
        : uniqPs
    );
    const capS = (al_truthy(hasCap) ? xarFmtCapSpec(capSpec) : ((!(evars === null)) ? stringJoin(evars, " ") : null));
    const kindCmt = (al_equal(kindTag, "local") ? "// local\n" : (al_equal(kindTag, "macro") ? "// macro\n" : ""));
    const capCmt = ((capS === null) ? "" : ("// !caps: " + xarSanitizeComment(capS, null) + "\n"));
    const uniqCmt = (
      (uniqAll === null)
        ? ""
        : ("// !unique: " + xarSanitizeComment(stringJoin(uniqAll, ", "), null) + "\n")
    );
    const decS = xarGoRenderContractComments(decs, "decreases", env1, stblFn, null);
    const reqS = xarGoRenderContractAsserts(reqs, "requires", env1, stblFn, null);
    const pstr = xarGoFmtParams(pnames, ptypes, hasRest, null);
    const bstr = ((ens === null) ? xarGoRenderStmts(body, retMode, 1n, env1, stblBody, multiRet, null) : (al_truthy(multiRet) ? (xarGoRenderContractComments(ens, "ensures", env1, stblFn, null) + xarGoRenderStmts(body, retMode, 1n, env1, stblBody, multiRet, null)) : (() => {
      const [resNm, envEns] = xarGoEnvAlloc(sym("result"), env1);
      const resBind = (
        ((tail(body) === null) && (!al_truthy(xarGoCompoundFormP(head(body)))))
          ? ("\t" + resNm + " := " + xarGoRenderRetExpr(head(body), env1, stblBody) + "\n")
          : ("\t" + resNm + " := func()" + retSp + " {\n" + xarGoRenderStmts(body, retMode, 2n, env1, stblBody, null, null) + "\t}()\n")
      );
      return (resBind + xarGoRenderContractAsserts(ens, "ensures", envEns, stblFn, null) + "\treturn " + resNm + "\n");
    })()));
    return (kindCmt + capCmt + uniqCmt + "func " + fnName + tdecl + "(" + pstr + ")" + retSp + " {\n" + decS + reqS + bstr + "}\n\n");
  }
}

/** Convert generic type parameter names to PascalCase Go type parameter identifiers. */
export function xarGoPascalTparams(tparams: unknown, kw: unknown, acc: unknown): unknown {
  if ((tparams === null)) {
    return reverse(acc);
  } else {
    return xarGoPascalTparams(tail(tparams), kw, cons(xarGoPascalIdent(head(tparams), kw), acc));
  }
}

/** Format Go generic type parameter declarations as `[T any, U any]` when non-empty. */
export function xarGoFmtTparamsDecl(tvars: unknown, acc: unknown): unknown {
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

/** Exported Go name of a trait, honoring the declaration's own casing. */
export function xarGoTraitName(traw: string, stbl: unknown, kw: unknown): string {
  return xarGoPascalIdent(al_map_get_or(stbl, ("__trait_pascal_" + stringDowncase(traw)), traw), kw);
}

/**
 * Go constraint one type parameter carries: the trait interface applied to the parameter itself, or
 * an inline interface when a parameter is constrained by several traits.
 */
export function xarGoBoundStr(cs: unknown, tv: string, stbl: unknown, kw: unknown, acc: XarStrlist): string {
  if ((cs === null)) {
    if ((tail(acc) === null)) {
      return head(acc);
    } else {
      return ("interface { " + stringJoin(reverse(acc), "; ") + " }");
    }
  } else {
    const tlow = stringDowncase(head(cs));
    const tf = xarTraitFormOf(tlow, stbl);
    const gen = (
      (tf === null)
        ? null
        : (() => {
          const [_tr, tyv] = xarTraitHdr(tf);
          return al_bool((!(al_equal(tyv, ""))));
        })()
    );
    const nm = xarGoTraitName(head(cs), stbl, kw);
    return xarGoBoundStr(tail(cs), tv, stbl, kw, cons((al_truthy(gen) ? (nm + "[" + tv + "]") : nm), acc));
  }
}

/**
 * Format a Go type parameter list carrying Wave-T9C bounds, falling back to `any` where a parameter
 * is unconstrained.
 */
export function xarGoTparamsDeclB(tvars: unknown, bounds: unknown, stbl: unknown, kw: unknown, acc: XarStrlist): string {
  if ((tvars === null)) {
    if ((acc === null)) {
      return "";
    } else {
      return ("[" + stringJoin(reverse(acc), ", ") + "]");
    }
  } else {
    const cs = ((bounds === null) ? null : head(bounds));
    return xarGoTparamsDeclB(tail(tvars), ((bounds === null) ? null : tail(bounds)), stbl, kw, cons(
      (head(tvars) + " " + ((cs === null) ? "any" : xarGoBoundStr(cs, head(tvars), stbl, kw, null))),
      acc
    ));
  }
}

/** Format the `name Type` parameters of a Go trait method or generated forwarder. */
export function xarGoSigParams(params: unknown, env: unknown, stbl: unknown, kw: unknown, tpset: unknown, acc: XarStrlist): string {
  if ((!pairp(params))) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const [psym, hasTy, ty] = xarSplitTypedItem(head(params));
    return xarGoSigParams(tail(params), env, stbl, kw, tpset, cons(
      (xarGoSanitizeIdent(al_str(psym), kw) + " " + (al_truthy(hasTy) ? xarGoRenderTypeTp(ty, kw, env, stbl, tpset) : "any")),
      acc
    ));
  }
}

/** Argument list of a generated Go forwarder, the parameter names in declaration order. */
export function xarGoSigArgs(params: unknown, kw: unknown, acc: XarStrlist): string {
  if ((!pairp(params))) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const [psym, _ht, _ty] = xarSplitTypedItem(head(params));
    return xarGoSigArgs(tail(params), kw, cons(xarGoSanitizeIdent(al_str(psym), kw), acc));
  }
}

/** Emit the method set of a Go trait interface. */
export function xarGoTraitMethods(ms: unknown, env: unknown, stbl: unknown, kw: unknown, tpset: unknown, acc: XarStrlist): string {
  if ((ms === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const [mraw, params, hasRet, ret] = xarTraitMethodParts(head(ms));
    return xarGoTraitMethods(tail(ms), env, stbl, kw, tpset, cons(
      ("\t" + xarGoSanitizeIdent(mraw, kw) + "(" + xarGoSigParams(params, env, stbl, kw, tpset, null) + ") " + (al_truthy(hasRet) ? xarGoRenderRetTypeTp(ret, kw, env, stbl, tpset) : "any") + "\n"),
      acc
    ));
  }
}

/** Render a Wave-T9C trait as a Go constraint interface over its type parameter. */
export function xarGoRenderTraitEnv(f: unknown, env: unknown, stbl: unknown): unknown {
  const [traw, tyvar] = xarTraitHdr(f);
  const kw = xarEnvKw(env);
  const tname = xarGoTraitName(traw, stbl, kw);
  const tv = (al_equal(tyvar, "") ? "" : xarGoPascalIdent(tyvar, kw));
  const tpset = (al_equal(tyvar, "") ? null : mapPut(new Map(), tyvar, tv));
  const stblTp = xarStblWithTpset(stbl, tpset);
  const body = xarGoTraitMethods(xarTraitMethods(f), env, stblTp, kw, tpset, null);
  return ("// " + xarSanitizeComment(xarTraitNote(tname), null) + "\n" + "type " + tname + (al_equal(tv, "") ? "" : ("[" + tv + " any]")) + " interface {\n" + body + "}\n\n");
}

/**
 * Resolve a per-impl function name in Go, applying the flattened inline-module prefix when the impl
 * lives inside a non-sole module so dictionary methods and forwarders match the emitted definition.
 */
export function xarGoModFnName(raw: string, env: unknown, stbl: unknown, kw: unknown): string {
  const cm = xarEnvCurmod(env);
  const base = xarGoSanitizeIdent(raw, kw);
  if (((!(cm === null)) && (!(al_truthy(xarGoSoleModP(cm, stbl)))))) {
    return xarGoFixHead((xarGoModFlatPfx(cm, kw) + "__" + base), kw);
  } else {
    return base;
  }
}

/**
 * Emit the Go dictionary methods of one impl, each forwarding to the per-impl function that carries
 * the rendered body.
 */
export function xarGoImplMethods(ds: unknown, recv: string, base: string, env: unknown, stbl: unknown, kw: unknown, acc: XarStrlist): string {
  if ((ds === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const d = head(ds);
    const mlow = stringDowncase(xarImplMemberName(d));
    const fn = xarGoModFnName((base + "-" + mlow), env, stbl, kw);
    const [params, hasRet, ret] = xarDefSigParts(d);
    return xarGoImplMethods(tail(ds), recv, base, env, stbl, kw, cons(
      ("func (" + recv + ") " + xarGoSanitizeIdent(mlow, kw) + "(" + xarGoSigParams(params, env, stbl, kw, null, null) + ") " + (al_truthy(hasRet) ? xarGoRenderRetType(ret, kw, env, stbl) : "any") + " {\n" + "\treturn " + fn + "(" + xarGoSigArgs(params, kw, null) + ")\n}\n\n"),
      acc
    ));
  }
}

/**
 * Format the `x any, y any` parameter list a Go forwarder declares: one forwarder spans every impl
 * of the method, so its parameters stay dynamically typed and each clause asserts its own types.
 */
export function xarGoAnyParams(params: unknown, kw: unknown, acc: XarStrlist): string {
  if ((!pairp(params))) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const [psym, _ht, _ty] = xarSplitTypedItem(head(params));
    return xarGoAnyParams(tail(params), kw, cons((xarGoSanitizeIdent(al_str(psym), kw) + " any"), acc));
  }
}

/**
 * Format one impl clause's arguments using the forwarder's own parameter names `fnames`, asserting
 * each argument to the type that impl declares so impls with different parameter names stay valid.
 */
export function xarGoAssertArgs(fnames: XarStrlist, params: unknown, env: unknown, stbl: unknown, kw: unknown, acc: XarStrlist): string {
  if (((fnames === null) || (!pairp(params)))) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const [_psym, hasTy, ty] = xarSplitTypedItem(head(params));
    const nm = head(fnames);
    return xarGoAssertArgs(tail(fnames), tail(params), env, stbl, kw, cons((al_truthy(hasTy) ? (nm + ".(" + xarGoRenderType(ty, kw, env, stbl) + ")") : nm), acc));
  }
}

/**
 * Emit one type-asserted `if` clause per impl in a Go multi-impl forwarder, adding a `len(...)`
 * check for length-indexed vector impls and leaving the last impl unguarded.
 */
export function xarGoForwarderClauses(defs: unknown, mlow: string, fnames: XarStrlist, vn: string, env: unknown, stbl: unknown, kw: unknown, acc: XarStrlist): string {
  if ((defs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const [traw, ty] = xarImplHdr(head(defs));
    const last = al_bool((tail(defs) === null));
    const d = head(xarFilter(
      xarImplMembers(head(defs)),
      ((m) => {
        return al_equal(stringDowncase(xarImplMemberName(m)), mlow);
      })
    ));
    const fn = xarGoModFnName((xarImplBaseRaw(traw, ty) + "-" + mlow), env, stbl, kw);
    const gty = xarGoRenderType(ty, kw, env, stbl);
    const vlen = xarTySizedLen(ty);
    const lchk = ((vlen >= 0n) ? (" && len(" + vn + ".(" + gty + ")) == " + al_str(vlen)) : "");
    const [params, _hr, _rt] = xarDefSigParts(d);
    const call = (fn + "(" + xarGoAssertArgs(fnames, params, env, stbl, kw, null) + ")");
    return xarGoForwarderClauses(tail(defs), mlow, fnames, vn, env, stbl, kw, cons(
      (
        al_truthy(last)
          ? ("\treturn " + call + "\n")
          : ("\tif _, ok := " + vn + ".(" + gty + "); ok" + lchk + " {\n" + "\t\treturn " + call + "\n\t}\n")
      ),
      acc
    ));
  }
}

/**
 * Check whether every impl in `defs` renders the same Go return type for `mlow`; return that common
 * type, or `"any"` when impls disagree (such as a method returning the trait's type parameter `a`).
 */
export function xarGoCommonRetType(defs: unknown, mlow: string, cur: string, env: unknown, stbl: unknown, kw: unknown): string {
  if ((defs === null)) {
    return cur;
  } else {
    const d = head(xarFilter(
      xarImplMembers(head(defs)),
      ((m) => {
        return al_equal(stringDowncase(xarImplMemberName(m)), mlow);
      })
    ));
    const [_p, hasRet, ret] = xarDefSigParts(d);
    const rty = (al_truthy(hasRet) ? xarGoRenderRetType(ret, kw, env, stbl) : "any");
    if (al_equal(cur, "")) {
      return xarGoCommonRetType(tail(defs), mlow, rty, env, stbl, kw);
    } else if (al_equal(xarStripBlkCmts(cur), xarStripBlkCmts(rty))) {
      return xarGoCommonRetType(tail(defs), mlow, cur, env, stbl, kw);
    } else {
      return "any";
    }
  }
}

/**
 * Emit the Go monomorphic forwarders of a trait: one package-level function per method, forwarding
 * to the single impl or asserting the implementing argument's type across several impls.
 */
export function xarGoTraitForwarders(mlows: unknown, tlow: unknown, tf: unknown, impls: unknown, env: unknown, stbl: unknown, kw: unknown, acc: XarStrlist): string {
  if ((mlows === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const mlow = head(mlows);
    const defs = xarFilter(
      impls,
      ((i) => {
        return xarImplHasMemberP(i, mlow);
      })
    );
    const skip = (al_bool((defs === null)) || al_bool((!(al_truthy(xarTraitOwnsMethodP(tlow, mlow, stbl))))));
    return xarGoTraitForwarders(tail(mlows), tlow, tf, impls, env, stbl, kw, (
      al_truthy(skip)
        ? acc
        : (() => {
          const d = head(xarFilter(
            xarImplMembers(head(defs)),
            ((m) => {
              return al_equal(stringDowncase(xarImplMemberName(m)), mlow);
            })
          ));
          const [params, hasRet, ret] = xarDefSigParts(d);
          const vars = xarGoSigArgs(params, kw, null);
          const didx = xarTraitDispatchIdx(mlow, tf);
          const names = xarMapList(
            xarParamSyms(params, null),
            ((ps) => {
              return xarGoSanitizeIdent(al_str(ps), kw);
            })
          );
          const vn = (((didx < 0n) || (didx >= xarProperListLen(names))) ? "" : nth(didx, names));
          const ordered = ((tail(defs) === null) ? defs : (al_equal(vn, "") ? [head(defs)] : defs));
          const single = al_bool((tail(ordered) === null));
          const retS = (
            al_truthy(single)
              ? (al_truthy(hasRet) ? xarGoRenderRetType(ret, kw, env, stbl) : "any")
              : xarGoCommonRetType(ordered, mlow, "", env, stbl, kw)
          );
          return cons(
            ("// " + xarSanitizeComment(
              ("Alien resolves trait method " + mlow + " statically; this view forwards to the impls."),
              null
            ) + "\n" + "func " + xarGoSanitizeIdent(mlow, kw) + "(" + (
              al_truthy(single)
                ? xarGoSigParams(params, env, stbl, kw, null, null)
                : xarGoAnyParams(params, kw, null)
            ) + ") " + retS + " {\n" + (
              al_truthy(single)
                ? ("\treturn " + (() => {
                  const [traw, ty] = xarImplHdr(head(ordered));
                  return xarGoModFnName((xarImplBaseRaw(traw, ty) + "-" + mlow), env, stbl, kw);
                })() + "(" + vars + ")\n")
                : xarGoForwarderClauses(ordered, mlow, names, vn, env, stbl, kw, null)
            ) + "}\n\n"),
            acc
          );
        })()
    ));
  }
}

/**
 * Render a Wave-T9C impl in Go: the per-impl functions, an empty dictionary type carrying the trait
 * methods, a compile-time conformance check (when the trait is declared in this unit), and the
 * monomorphic forwarders.
 */
export function xarGoRenderImplEnv(f: unknown, env: unknown, stbl: unknown): unknown {
  const [traw, ty] = xarImplHdr(f);
  const kw = xarEnvKw(env);
  const tlow = stringDowncase(traw);
  const tname = xarGoTraitName(traw, stbl, kw);
  const base = xarImplBaseRaw(traw, ty);
  const recv = xarGoPascalIdent(base, kw);
  const ds = xarImplMembers(f);
  const bodies = xarGoRenderImplBodies(xarImplRenamedMembers(f), env, stbl, null);
  const tf = xarTraitFormOf(tlow, stbl);
  const gen = (
    (tf === null)
      ? null
      : (() => {
        const [_tr, tyv] = xarTraitHdr(tf);
        return al_bool((!(al_equal(tyv, ""))));
      })()
  );
  const tystr = xarGoRenderType(ty, kw, env, stbl);
  const conf = (
    (tf === null)
      ? ""
      : ("var _ " + tname + (al_truthy(gen) ? ("[" + tystr + "]") : "") + " = " + recv + "{}\n\n")
  );
  const fwd = (
    al_truthy(xarImplIsLastP(f, xarTraitImpls(tlow, stbl)))
      ? xarGoTraitForwarders(xarTraitMethodLows(tf, xarTraitImpls(tlow, stbl)), tlow, tf, xarTraitImpls(tlow, stbl), env, stbl, kw, null)
      : ""
  );
  return (bodies + "// " + xarSanitizeComment(("Alien impl (" + tname + " " + xarTyExprLabel(ty) + ")"), null) + "\n" + "type " + recv + " struct{}\n\n" + xarGoImplMethods(ds, recv, base, env, stbl, kw, null) + conf + fwd);
}

/** Render the per-impl member functions of an impl with the ordinary Go function renderer. */
export function xarGoRenderImplBodies(ds: unknown, env: unknown, stbl: unknown, acc: XarStrlist): string {
  if ((ds === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xarGoRenderImplBodies(tail(ds), env, stbl, cons(xarGoRenderDefunEnv(head(ds), "pub", env, stbl), acc));
  }
}

/** Format Go generic type argument applications as `[T, U]` when non-empty. */
export function xarGoFmtTparamsUse(tvars: unknown): unknown {
  if ((tvars === null)) {
    return "";
  } else {
    return ("[" + stringJoin(tvars, ", ") + "]");
  }
}

/** Prepare deduplicated exported Go field names, constructor param names, and field types, adding `*` on direct self-recursive fields. */
export function xarGoPrepStructFields(fields: unknown, env: unknown, stbl: unknown, kw: unknown, slow: unknown, tpset: unknown, accFn: unknown, accPn: unknown, accT: unknown, seenF: unknown): unknown {
  if ((fields === null)) {
    return [reverse(accFn), reverse(accPn), reverse(accT)];
  } else {
    const [fsym, hasTy, ty] = xarSplitTypedItem(head(fields));
    const fbase = xarGoFieldName(al_str(fsym), kw);
    const fnm = (seenF.has(fbase) ? xarMangleFresh(fbase, 2n, seenF, seenF) : fbase);
    const pnm = xarGoSanitizeIdent(al_str(fsym), kw);
    const fty0 = (al_truthy(hasTy) ? xarGoRenderTypeTp(ty, kw, env, stbl, tpset) : "any");
    const isSelf = (
      al_truthy(hasTy)
        ? (
          al_bool((!(slow === null))) &&
          (
            (symbolp(ty) && al_equal(stringDowncase(al_str(ty)), slow)) ||
            (pairp(ty) && (symbolp(head(ty)) && al_equal(stringDowncase(al_str(head(ty))), slow)))
          )
        )
        : null
    );
    const fty = (al_truthy(isSelf) ? ("*" + fty0) : fty0);
    return xarGoPrepStructFields(tail(fields), env, stbl, kw, slow, tpset, cons(fnm, accFn), cons(pnm, accPn), cons(fty, accT), mapPut(seenF, fnm, true));
  }
}

/** Format Go struct field declarations as tab-indented `Field Type` lines. */
export function xarGoStructFieldLines(fnames: unknown, ftypes: unknown, acc: unknown): unknown {
  if ((fnames === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xarGoStructFieldLines(tail(fnames), tail(ftypes), cons(("\t" + head(fnames) + " " + head(ftypes) + "\n"), acc));
  }
}

/** Format constructor parameter declarations as comma-separated `name Type` pairs for Go `make<Struct>` helpers. */
export function xarGoCtorParams(pnames: unknown, ftypes: unknown, acc: unknown): unknown {
  if ((pnames === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    return xarGoCtorParams(tail(pnames), tail(ftypes), cons((head(pnames) + " " + head(ftypes)), acc));
  }
}

/** Format struct literal field initializers as comma-separated `Field: param` pairs for Go constructors. */
export function xarGoCtorInits(fnames: unknown, pnames: unknown, acc: unknown): unknown {
  if ((fnames === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    return xarGoCtorInits(tail(fnames), tail(pnames), cons((head(fnames) + ": " + head(pnames)), acc));
  }
}

/** Render `(struct ...)` / `(defstruct ...)` as a Go `type ... struct` declaration plus a `make*` constructor unless user-defined. */
export function xarGoRenderDefstructEnv(form: unknown, env: unknown, stbl: unknown): unknown {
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

/**
 * Render each `(data ...)` ADT variant as a Go struct type, omitting the marker method for 1-variant
 * same-name ADTs and disambiguating any colliding variant struct name in multi-variant ADTs.
 */
export function xarGoRenderDataVariants(variants: unknown, env: unknown, tname: unknown, tvars: unknown, tpset: unknown, stbl: unknown, kw: unknown, omitIface: unknown, acc: unknown): unknown {
  if ((variants === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const v = head(variants);
    const vraw = (pairp(v) ? al_str(head(v)) : al_str(v));
    const vname0 = xarGoLookupPascal(vraw, env, stbl, kw);
    const vname = (((!al_truthy(omitIface)) && al_equal(vname0, tname)) ? (vname0 + "Variant") : vname0);
    const fields = (pairp(v) ? tail(v) : null);
    const tdecl = xarGoFmtTparamsDecl(tvars, null);
    const tuse = xarGoFmtTparamsUse(tvars);
    const marker = ("is" + tname + "()");
    const [fnames, _pnames, ftypes] = xarGoPrepStructFields(fields, env, stbl, kw, null, tpset, null, null, null, new Map());
    const mdef = (al_truthy(omitIface) ? "" : ("func (" + vname + tuse + ") " + marker + " {}\n\n"));
    const vdef = (
      (fnames === null)
        ? ("type " + vname + tdecl + " struct{}\n\n" + mdef)
        : ("type " + vname + tdecl + " struct {\n" + xarGoStructFieldLines(fnames, ftypes, null) + "}\n\n" + mdef)
    );
    return xarGoRenderDataVariants(tail(variants), env, tname, tvars, tpset, stbl, kw, omitIface, cons(vdef, acc));
  }
}

/**
 * Render an algebraic `(data ...)` type as a Go sealed marker interface followed by concrete variant
 * struct types, or directly as a concrete struct when a single variant shares the ADT's exact name.
 */
export function xarGoRenderDataEnv(form: unknown, env: unknown, stbl: unknown): unknown {
  const [_tsym, tnameRaw, tparams] = xarSplitTypeHdr(head(tail(form)));
  const kw = xarEnvKw(env);
  const tname = xarGoLookupPascal(tnameRaw, env, stbl, kw);
  const [tvars, tpset] = xarDisambigTparams(tparams, kw, true);
  const stblTp = xarStblWithTpset(stbl, tpset);
  const tdecl = xarGoFmtTparamsDecl(tvars, null);
  const vs = tail(tail(form));
  const singleSame = (
    pairp(vs)
      ? (
        (tail(vs) === null)
          ? (() => {
            const v0 = head(vs);
            const vraw = (pairp(v0) ? al_str(head(v0)) : al_str(v0));
            return al_equal(xarGoLookupPascal(vraw, env, stbl, kw), tname);
          })()
          : null
      )
      : null
  );
  const iface = (
    al_truthy(singleSame)
      ? ""
      : ("type " + tname + tdecl + " interface {\n\tis" + tname + "()\n}\n\n")
  );
  const vdefs = xarGoRenderDataVariants(vs, env, tname, tvars, tpset, stblTp, kw, singleSame, null);
  return (iface + vdefs);
}

/** Render a `(type Alias Target)` or generic `(type (Alias tp1 ...) Target)` declaration as a Go type alias. */
export function xarGoRenderTypeAliasEnv(form: unknown, env: unknown, stbl: unknown): unknown {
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
export function xarGoRenderImport(args: unknown, stbl: unknown): unknown {
  if (((args === null) || (!symbolp(head(args))))) {
    return "";
  } else {
    const mraw = al_str(head(args));
    const mlow = stringDowncase(mraw);
    if (al_truthy(xarInlineModP(mlow, stbl))) {
      return "";
    } else {
      const [hasAl, alias, hasOn, onlys] = xarParseImportOpts(tail(args), null, null, null, null);
      const ap = (al_truthy(hasAl) ? (" as " + al_str(alias)) : "");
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
export function xarGoRenderModuleEnv(form: unknown, env: unknown, stbl: unknown, annotate: unknown, docmap: unknown, docPfx: unknown): unknown {
  const mname = al_str(head(tail(form)));
  const mlow = stringDowncase(mname);
  const body = tail(tail(form));
  const menv0 = xarEnvWithMod(xarEnvWithUsed(xarGoEnvEmpty(stbl), xarEnvUsed(env)), mlow, new Map(), new Map());
  const menv = xarGoEnvSeedTopDefs(body, menv0, stbl);
  const bstr = xarGoRenderTopLoop(body, stbl, annotate, menv, docmap, docPfx, 0n, null);
  return ("// module " + xarSanitizeComment(mname, null) + "\n\n" + bstr);
}

/** Dispatch a top-level or module form to its Go renderer, wrapping bare expressions in `func init()` blocks. */
export function xarGoRenderTopForm(f: unknown, env: unknown, stbl: unknown, annotate: unknown, docmap: unknown, docPfx: unknown, idx: unknown): unknown {
  if ((pairp(f) && symbolp(head(f)))) {
    const hn = al_str(head(f));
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
      const vnm = xarGoSanitizeIdent(al_str(head(tail(f))), xarEnvKw(env));
      const vval = ((flen >= 3n) ? xarGoRenderExpr(head(tail(tail(f))), env, stbl) : "nil");
      return ("var " + vnm + " = " + vval + "\n\n");
    } else if (al_equal(hn, "export")) {
      return ("// export: " + xarSanitizeComment(stringJoin(xarExportNames(tail(f), null), ", "), null) + "\n\n");
    } else if (al_equal(hn, "extern-c")) {
      return xarRenderExternC(f, env, "go");
    } else if (al_equal(hn, "export-c")) {
      return xarRenderExportC(f, env, "go");
    } else if (al_equal(hn, "import")) {
      return xarGoRenderImport(tail(f), stbl);
    } else if ((al_equal(hn, "module") && (flen >= 2n) && symbolp(head(tail(f))))) {
      const cpfx = (al_equal(docPfx, "t:") ? ("m:" + al_str(idx) + ":") : "");
      return xarGoRenderModuleEnv(f, env, stbl, annotate, docmap, cpfx);
    } else if (al_truthy(xarTraitFormP(f))) {
      return xarGoRenderTraitEnv(f, env, stbl);
    } else if (al_truthy(xarImplFormP(f))) {
      return xarGoRenderImplEnv(f, env, stbl);
    } else {
      return ("func init() {\n" + xarGoRenderStmts([f], "void", 1n, env, stbl, null, null) + "}\n\n");
    }
  } else {
    return ("func init() {\n" + xarGoRenderStmts([f], "void", 1n, env, stbl, null, null) + "}\n\n");
  }
}

/** Walk top-level or module forms in order, applying imports to the scope and prepending positional docblocks and optional `--annotate` lines. */
export function xarGoRenderTopLoop(forms: unknown, stbl: unknown, annotate: unknown, env: unknown, docmap: unknown, docPfx: unknown, idx: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const f = head(forms);
    const isImp = (pairp(f) && (symbolp(head(f)) && al_equal(al_str(head(f)), "import")));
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
export function xarGoPreludeCode(used: unknown): unknown {
  return (((used.has("AlSym") || used.has("alSym")) ? "type AlSym string\n\n" : "") + (used.has("AlPid") ? "type AlPid[M any] any\n\n" : "") + (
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
    used.has("alShl")
      ? "func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }\n"
      : ""
  ) + (used.has("alShr") ? "func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }\n" : "") + (
    used.has("alAt")
      ? ("func alAt(v any, i int64) any {\n" + "\tswitch x := v.(type) {\n" + "\tcase string:\n" + "\t\tif i < 0 { i += int64(len(x)) }\n" + "\t\treturn int64(x[i])\n" + "\tcase []any:\n" + "\t\tif i < 0 { i += int64(len(x)) }\n" + "\t\treturn x[i]\n" + "\tcase []float64:\n" + "\t\tif i < 0 { i += int64(len(x)) }\n" + "\t\treturn x[i]\n" + "\tcase []int64:\n" + "\t\tif i < 0 { i += int64(len(x)) }\n" + "\t\treturn x[i]\n" + "\tcase []float32:\n" + "\t\tif i < 0 { i += int64(len(x)) }\n" + "\t\treturn float64(x[i])\n" + "\tcase []int32:\n" + "\t\tif i < 0 { i += int64(len(x)) }\n" + "\t\treturn int64(x[i])\n" + "\tcase []uint8:\n" + "\t\tif i < 0 { i += int64(len(x)) }\n" + "\t\treturn int64(x[i])\n" + "\tdefault:\n" + "\t\treturn nil\n" + "\t}\n" + "}\n")
      : ""
  ) + (used.has("alVecRef") ? "func alVecRef(v any, i int64) any { return alAt(v, i) }\n" : "") + (
    used.has("alVecFromList")
      ? ("func alVecFromList(xs any) []any {\n" + "\tif s, ok := xs.([]any); ok {\n" + "\t\tout := make([]any, len(s))\n" + "\t\tcopy(out, s)\n" + "\t\treturn out\n" + "\t}\n" + "\tvar out []any\n" + "\tfor p, ok := xs.(AlPair); ok; p, ok = xs.(AlPair) {\n" + "\t\tout = append(out, p.Head)\n" + "\t\txs = p.Tail\n" + "\t}\n" + "\treturn out\n" + "}\n")
      : ""
  ) + (
    used.has("alVecSum")
      ? ("func alVecSum(v any) any {\n" + "\tswitch xs := v.(type) {\n" + "\tcase []float64:\n" + "\t\tvar s float64\n" + "\t\tfor _, x := range xs {\n" + "\t\t\ts += x\n" + "\t\t}\n" + "\t\treturn s\n" + "\tcase []float32:\n" + "\t\tvar s float64\n" + "\t\tfor _, x := range xs {\n" + "\t\t\ts += float64(x)\n" + "\t\t}\n" + "\t\treturn s\n" + "\tcase []int64:\n" + "\t\tvar s int64\n" + "\t\tfor _, x := range xs {\n" + "\t\t\ts += x\n" + "\t\t}\n" + "\t\treturn s\n" + "\tcase []int32:\n" + "\t\tvar s int64\n" + "\t\tfor _, x := range xs {\n" + "\t\t\ts += int64(x)\n" + "\t\t}\n" + "\t\treturn s\n" + "\tcase []uint8:\n" + "\t\tvar s int64\n" + "\t\tfor _, x := range xs {\n" + "\t\t\ts += int64(x)\n" + "\t\t}\n" + "\t\treturn s\n" + "\tcase []any:\n" + "\t\tvar sf float64\n" + "\t\tvar si int64\n" + "\t\tisF := false\n" + "\t\tfor _, e := range xs {\n" + "\t\t\tswitch n := e.(type) {\n" + "\t\t\tcase float64:\n" + "\t\t\t\tif !isF {\n" + "\t\t\t\t\tsf = float64(si)\n" + "\t\t\t\t\tisF = true\n" + "\t\t\t\t}\n" + "\t\t\t\tsf += n\n" + "\t\t\tcase int64:\n" + "\t\t\t\tif isF {\n" + "\t\t\t\t\tsf += float64(n)\n" + "\t\t\t\t} else {\n" + "\t\t\t\t\tsi += n\n" + "\t\t\t\t}\n" + "\t\t\tcase int:\n" + "\t\t\t\tif isF {\n" + "\t\t\t\t\tsf += float64(n)\n" + "\t\t\t\t} else {\n" + "\t\t\t\t\tsi += int64(n)\n" + "\t\t\t\t}\n" + "\t\t\t}\n" + "\t\t}\n" + "\t\tif isF {\n" + "\t\t\treturn sf\n" + "\t\t}\n" + "\t\treturn si\n" + "\tdefault:\n" + "\t\treturn int64(0)\n" + "\t}\n" + "}\n")
      : ""
  ) + (
    used.has("alVecGetOr")
      ? ("func alVecGetOr(v any, i any, d any) any {\n" + "\txs, ok := v.([]any)\n" + "\tif !ok {\n" + "\t\tpanic(\"vec-get-or: expected vec\")\n" + "\t}\n" + "\tvar idx int64\n" + "\tswitch iv := i.(type) {\n" + "\tcase int64:\n" + "\t\tidx = iv\n" + "\tcase int:\n" + "\t\tidx = int64(iv)\n" + "\tdefault:\n" + "\t\tpanic(\"vec-get-or: expected integer index\")\n" + "\t}\n" + "\tif idx < 0 {\n" + "\t\tidx += int64(len(xs))\n" + "\t}\n" + "\tif idx < 0 || idx >= int64(len(xs)) {\n" + "\t\treturn d\n" + "\t}\n" + "\treturn xs[idx]\n" + "}\n")
      : ""
  ) + (
    used.has("alLen")
      ? ("func alLen(v any) int64 {\n" + "\tswitch x := v.(type) {\n" + "\tcase string:\n" + "\t\treturn int64(len(x))\n" + "\tcase []any:\n" + "\t\treturn int64(len(x))\n" + "\tcase []float64:\n" + "\t\treturn int64(len(x))\n" + "\tcase []int64:\n" + "\t\treturn int64(len(x))\n" + "\tcase []float32:\n" + "\t\treturn int64(len(x))\n" + "\tcase []int32:\n" + "\t\treturn int64(len(x))\n" + "\tcase []uint8:\n" + "\t\treturn int64(len(x))\n" + "\tcase map[any]any:\n" + "\t\treturn int64(len(x))\n" + "\tdefault:\n" + "\t\treturn 0\n" + "\t}\n" + "}\n")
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
export function xarGoRenderPrelude(body: unknown): unknown {
  const names = xarHelpersUsedLoop(xarGoHelperNames(), body, null);
  const u0 = xarListToSet(names);
  const u1 = ((u0.has("alAnd") || u0.has("alOr")) ? mapPut(u0, "alTruthy", true) : u0);
  const u2 = (u1.has("alVecRef") ? mapPut(u1, "alAt", true) : u1);
  const u2b = (u2.has("alEqual") ? mapPut(u2, "alEq", true) : u2);
  const u3 = (al_truthy(xarStrContainsP(body, "AlSym")) ? mapPut(u2b, "AlSym", true) : u2b);
  const u4 = (al_truthy(xarStrContainsP(body, "AlPid")) ? mapPut(u3, "AlPid", true) : u3);
  const u5 = (
    (al_truthy(xarStrContainsP(body, "AlPair")) ||
      u4.has("alListHeadOr") ||
      u4.has("alVecFromList"))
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
export function xarGoRenderBanner(stats: unknown, pkgName: unknown): unknown {
  const df = al_at(stats, 0n);
  const st = al_at(stats, 1n);
  const ef = al_at(stats, 2n);
  const head_2 = ("// [Alien pure view (go) | " + al_str(df) + " fns, " + al_str(st) + " structs | " + al_str(ef) + " effectful]\n");
  const eff = xarFormatEffects(stats);
  const effLine = ((eff === null) ? "" : ("// effects: " + eff + "\n"));
  return (head_2 + effLine + "package " + pkgName + "\n\n");
}

/** Extract raw parameter type annotations (or nil for untyped params) from a Go function parameter list. */
export function xarGoExtractParamTys(ps: unknown, stbl: unknown, acc: unknown): unknown {
  if ((!pairp(ps))) {
    return reverse(acc);
  } else if ((symbolp(head(ps)) && al_equal(stringDowncase(al_str(head(ps))), "&rest"))) {
    if (pairp(tail(ps))) {
      const [_sym, hasTy, ty, _hp, _pred] = xarSplitTypedParam(head(tail(ps)));
      return reverse(cons((al_truthy(hasTy) ? xarRestElemTy(ty, null, stbl) : null), acc));
    } else {
      return reverse(acc);
    }
  } else {
    const [_sym, hasTy, ty, _hp, _pred] = xarSplitTypedParam(head(ps));
    return xarGoExtractParamTys(tail(ps), stbl, cons((al_truthy(hasTy) ? ty : null), acc));
  }
}

/**
 * Record Go generic-ADT parent links and colliding multi-variant `<Name>Variant` renames for every
 * variant of a `(data ...)` declaration in `stbl`.
 */
export function xarGoPrescanDataVariants(vs: unknown, modPfx: unknown, tlow: unknown, tname: unknown, isMulti: unknown, isGen: unknown, menv: unknown, kw: unknown, stbl: unknown): unknown {
  if ((!pairp(vs))) {
    return stbl;
  } else {
    const v = head(vs);
    const vraw = (pairp(v) ? al_str(head(v)) : al_str(v));
    const vlow = stringDowncase(vraw);
    const vkey = ((modPfx === null) ? vlow : (modPfx + "/" + vlow));
    const vname = xarGoLookupPascal(vraw, menv, stbl, kw);
    const same = (al_equal(tlow, vlow) || al_equal(tname, vname));
    const s1 = ((al_truthy(same) && (!al_truthy(isMulti))) ? mapPut(stbl, ("__go_single___adt_" + vkey), true) : ((al_truthy(same) && al_truthy(isMulti)) ? mapPut(stbl, ("__go_vrename___adt_" + vkey), (vname + "Variant")) : stbl));
    const s2 = (al_truthy(isGen) ? mapPut(s1, ("__go_vgeneric___adt_" + vkey), tname) : s1);
    return xarGoPrescanDataVariants(tail(vs), modPfx, tlow, tname, isMulti, isGen, menv, kw, s2);
  }
}

/**
 * Prescan Go single-variant and multi-variant same-name ADTs, generic ADT variant links, and function
 * parameter type lists into `stbl` so constructors and matches emit `go vet`-clean Go code.
 */
export function xarGoPrescanExtras(forms: unknown, modPfx: unknown, kw: unknown, stbl: unknown): unknown {
  if ((forms === null)) {
    return stbl;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarGoPrescanExtras(rem, modPfx, kw, stbl);
    } else {
      const hn = al_str(head(f));
      const flen = xarProperListLen(f);
      if ((al_equal(hn, "module") && (flen >= 2n) && symbolp(head(tail(f))))) {
        const mpfx = stringDowncase(al_str(head(tail(f))));
        const s1 = xarGoPrescanExtras(tail(tail(f)), mpfx, kw, stbl);
        return xarGoPrescanExtras(rem, modPfx, kw, s1);
      } else if ((al_equal(hn, "data") &&
        (flen >= 3n) &&
        (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
        const [_tsym, traw, tps] = xarSplitTypeHdr(head(tail(f)));
        const vs = tail(tail(f));
        const tlow = stringDowncase(traw);
        const menv = xarEnvWithMod(xarGoEnvEmpty(stbl), modPfx, new Map(), new Map());
        const tname = xarGoLookupPascal(traw, menv, stbl, kw);
        const isMulti = (pairp(vs) && pairp(tail(vs)));
        const isGen = al_bool((!(tps === null)));
        const s1 = xarGoPrescanDataVariants(vs, modPfx, tlow, tname, isMulti, isGen, menv, kw, stbl);
        return xarGoPrescanExtras(rem, modPfx, kw, s1);
      } else if (((flen >= 3n) &&
        (al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local")) &&
        al_truthy(xarFnHdrP(head(tail(f)))))) {
        const [_fsym, fraw, _tps] = xarSplitFnHdr(head(tail(f)));
        const params = head(tail(tail(f)));
        const ptys = (pairp(params) ? xarGoExtractParamTys(params, stbl, null) : null);
        const flow = stringDowncase(fraw);
        const fkey = ((modPfx === null) ? flow : (modPfx + "/" + flow));
        const s1 = ((ptys === null) ? stbl : mapPut(stbl, ("__go_fn_ptys_" + fkey), ptys));
        return xarGoPrescanExtras(rem, modPfx, kw, s1);
      } else {
        return xarGoPrescanExtras(rem, modPfx, kw, stbl);
      }
    }
  }
}

/** Full Go rendering pipeline combining prescan, injective mangling, sole-module package detection, selective prelude, and UTF-8 sanitization. */
export function xarRenderGoProgramFull(forms: unknown, annotate: unknown, cases: unknown, docs: unknown): unknown {
  const r = (() => {
    const stats = xarPrescanWithCases(forms, cases);
    const kw = xarGoBuildMangle(forms, al_at(stats, 7n));
    const soleMod = xarGoDetectSoleMod(forms);
    const pkgName = xarGoPkgName(soleMod, kw);
    const stbl0 = xarFixPascalCollisions(mapPut(al_at(stats, 7n), "__kw_go", kw));
    const stbl1 = ((soleMod === null) ? stbl0 : mapPut(stbl0, "__go_sole_mod", soleMod));
    const stbl = xarGoPrescanExtras(forms, null, kw, stbl1);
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
export function xarRenderGoProgram(forms: unknown, annotate: unknown, cases: unknown): unknown {
  return xarRenderGoProgramFull(forms, annotate, cases, new Map());
}

/** Render an Alien file to Go using raw source text to preserve declaration casing and `;;` docblocks. */
export function xarRenderGoProgramSrc(src: unknown, forms: unknown, annotate: unknown): unknown {
  return xarRenderGoProgramFull(forms, annotate, xarScanDeclCases(src), xarScanDocblocks(src));
}

