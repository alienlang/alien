// [Alien pure view (ts) | 108 fns, 0 structs | 0 effectful]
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

/**
 * Lowercased head name of a record type form (`"record"` or `"!record"`), else nil, so callers can test a raw
 * annotation without parsing it.
 */
export function xaRecHeadName(typ: unknown): unknown {
  if ((pairp(typ) && symbolp(head(typ)) && (!(head(typ) === null)))) {
    const s = stringDowncase(al_str(head(typ)));
    if ((al_equal(s, "record") || al_equal(s, "!record"))) {
      return s;
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** True when a raw type annotation is a `(record ...)` or `(!record ...)` form. */
export function xaRecTypeP(typ: unknown): unknown {
  return al_bool((!(xaRecHeadName(typ) === null)));
}

/** True when a raw type annotation is the unique (FBIP) record form `(!record ...)`. */
export function xaRecUniqueP(typ: unknown): unknown {
  return al_equal(xaRecHeadName(typ), "!record");
}

/**
 * True for every byte a record key may carry: printable, and none of the reader's delimiters, so a key always
 * survives the canonical `format-sexp` round trip unchanged.
 */
export function xaRecKeyByteOkP(c: unknown): unknown {
  return (
    al_bool((c > 32n)) &&
    (
      al_bool((c < 127n)) &&
      (
        al_bool((!(al_equal(c, 40n)))) &&
        (
          al_bool((!(al_equal(c, 41n)))) &&
          (
            al_bool((!(al_equal(c, 124n)))) &&
            (
              al_bool((!(al_equal(c, 34n)))) &&
              (
                al_bool((!(al_equal(c, 39n)))) &&
                (
                  al_bool((!(al_equal(c, 59n)))) &&
                  (al_bool((!(al_equal(c, 96n)))) && al_bool((!(al_equal(c, 92n)))))
                )
              )
            )
          )
        )
      )
    )
  );
}

/** Scans the bytes of a key name from index `i`, failing on the first byte `xa-rec-key-byte-ok-p` rejects. */
export function xaRecKeyCharsOkP(s: unknown, i: unknown): unknown {
  if ((i >= al_len(s))) {
    return true;
  } else if (al_truthy(xaRecKeyByteOkP(al_at(s, i)))) {
    return xaRecKeyCharsOkP(s, (i + 1n));
  } else {
    return null;
  }
}

/**
 * Print name of a keyword symbol usable as a record key (`:host`), else nil. The reader already folded the
 * case, so the name is the exact runtime key.
 */
export function xaRecKwName(x: unknown): unknown {
  if ((symbolp(x) && (!(x === null)) && (!(al_eq(x, true))))) {
    const s = al_str(x);
    if (((al_len(s) >= 2n) && al_equal(al_at(s, 0n), 58n) && al_truthy(xaRecKeyCharsOkP(s, 1n)))) {
      return s;
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** True when symbol `x` is spelled `nm` (case-insensitively), used for the `&open` and `:opt` markers. */
export function xaRecSymIsP(x: unknown, nm: unknown): unknown {
  return (symbolp(x) && (al_bool((!(x === null))) && al_equal(stringDowncase(al_str(x)), nm)));
}

/**
 * Byte-wise lexicographic `<` on strings, the canonical field order (no string comparison builtin exists in
 * Stage-0).
 */
export function xaRecStrLt(a: unknown, b: unknown): unknown {
  return xaRecStrLtAt(a, b, 0n);
}

/** Worker of `xa-rec-str-lt` comparing from byte `i`. */
export function xaRecStrLtAt(a: unknown, b: unknown, i: unknown): unknown {
  if ((i >= al_len(b))) {
    return null;
  } else if ((i >= al_len(a))) {
    return true;
  } else if ((al_at(a, i) < al_at(b, i))) {
    return true;
  } else if ((al_at(a, i) > al_at(b, i))) {
    return null;
  } else {
    return xaRecStrLtAt(a, b, (i + 1n));
  }
}

/** Inserts field `f` (`(key req rawT)`) into the key-sorted field list `xs`, rebuilding the prefix in `pre`. */
export function xaRecInsertField(f: unknown, xs: unknown, pre: unknown): unknown {
  if ((xs === null)) {
    return xaRevPrepend(pre, [f]);
  } else if (al_truthy(xaRecStrLt(head(f), head(head(xs))))) {
    return xaRevPrepend(pre, cons(f, xs));
  } else {
    return xaRecInsertField(f, tail(xs), cons(head(xs), pre));
  }
}

/** Raises the malformed-field diagnostic of Section 4.8 for record field item `it`. */
export function xaRecMalformed(it: unknown): unknown {
  throw new Error(("Type error: malformed record field " + (formatSexp(it) + ", expected (:key T) or (:key :opt T)")));
}

/** Parses one field item into `(key req rawT)`, rejecting malformed shapes and non-keyword keys. */
export function xaRecParseField(it: unknown): unknown {
  if (((pairp(it) === null) || (xaProperListP(it) === null))) {
    return xaRecMalformed(it);
  } else {
    const n = xaListLen(it);
    const k = head(it);
    if (((!(al_equal(n, 2n))) && (!(al_equal(n, 3n) && al_truthy(xaRecSymIsP(nth(1n, it), ":opt")))))) {
      return xaRecMalformed(it);
    } else if ((xaRecKwName(k) === null)) {
      throw new Error(("Type error: record key must be a keyword symbol, got " + formatSexp(k)));
    } else if (al_equal(n, 2n)) {
      return [xaRecKwName(k), true, nth(1n, it)];
    } else {
      return [xaRecKwName(k), null, nth(2n, it)];
    }
  }
}

/** Validates the tail after `&open`: nothing, or one plain row-variable symbol, and nothing after it. */
export function xaRecParseOpenTail(rest: unknown): unknown {
  if ((rest === null)) {
    return null;
  } else if (((tail(rest) === null) &&
    symbolp(head(rest)) &&
    (!(head(rest) === null)) &&
    (!(al_eq(head(rest), true))) &&
    (xaRecKwName(head(rest)) === null) &&
    (al_len(al_str(head(rest))) > 0n) &&
    (!(al_equal(al_at(al_str(head(rest)), 0n), 38n))) &&
    (!(al_equal(al_at(al_str(head(rest)), 0n), 33n))))) {
    return stringDowncase(al_str(head(rest)));
  } else {
    throw new Error("Type error: &open must end a record type");
  }
}

/**
 * Walks the items of a record form into sorted fields, rejecting duplicate keys and a misplaced `&open`;
 * returns `(fields open-p rowvar)`.
 */
export function xaRecParseItems(items: unknown, fields: unknown, seen: unknown): unknown {
  if ((items === null)) {
    return [fields, null, null];
  } else if ((pairp(items) === null)) {
    throw new Error("Type error: malformed record type");
  } else if (al_truthy(xaRecSymIsP(head(items), "&open"))) {
    return [fields, true, xaRecParseOpenTail(tail(items))];
  } else {
    const f = xaRecParseField(head(items));
    const k = head(f);
    if ((!(xaSbHasP(k, seen) === null))) {
      throw new Error(("Type error: duplicate record key " + k));
    } else {
      return xaRecParseItems(tail(items), xaRecInsertField(f, fields, null), xaAvlPut(k, true, seen));
    }
  }
}

/**
 * Parses a record type form into `(fields open-p rowvar unique-p)`; `fields` is sorted by key and each field is
 * `(key required-p raw-type)`.
 */
export function xaRecParse(typ: unknown): unknown {
  const r = xaRecParseItems(tail(typ), null, null);
  return [nth(0n, r), nth(1n, r), nth(2n, r), xaRecUniqueP(typ)];
}

/** Field list of a parsed record. */
export function xaRecPFields(pr: unknown): unknown {
  return nth(0n, pr);
}

/** Open flag of a parsed record. */
export function xaRecPOpen(pr: unknown): unknown {
  return nth(1n, pr);
}

/** Row variable name (lowercase) of a parsed record, or nil. */
export function xaRecPRow(pr: unknown): unknown {
  return nth(2n, pr);
}

/** Maximum record nesting depth (Section 4.1). */
export function xaRecDepthLim(): unknown {
  return 16n;
}

/** Raises the nesting-depth diagnostic once `depth` exceeds the limit. */
export function xaRecChkDepth(depth: unknown): unknown {
  if ((depth > xaRecDepthLim())) {
    throw new Error("Type error: record type nests deeper than 16 levels");
  } else {
    return true;
  }
}

/** Key names of a field list, in order. */
export function xaRecFieldKeys(fields: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    return xaRecFieldKeys(tail(fields), cons(head(head(fields)), acc));
  }
}

/** Joins key names with `", "` for diagnostics (`:host, :port`). */
export function xaRecJoinKeys(ks: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else if (al_equal(acc, "")) {
    return xaRecJoinKeys(tail(ks), head(ks));
  } else {
    return xaRecJoinKeys(tail(ks), (acc + (", " + head(ks))));
  }
}

/** Lowercased symbol of `x` (nil and `t` kept), the spelling every declaration table is keyed by. */
export function xaRecLowSym(x: unknown): unknown {
  if ((x === null)) {
    return null;
  } else if (al_eq(x, true)) {
    return true;
  } else {
    return stringToSymbol(stringDowncase(al_str(x)));
  }
}

/**
 * True when a lowercase type name is a type parameter in the normalization context `tpctx`
 * (`(stbl isstypes tpset allow_alltp)`), so the canonical form erases it to `any`.
 */
export function xaRecTparamP(low: unknown, tpctx: unknown): unknown {
  return (
    (!(tpctx === null))
      ? (
        ((!(nth(2n, tpctx) === null)) && (!(xaSbHasP(low, nth(2n, tpctx)) === null)))
          ? true
          : (al_truthy(nth(3n, tpctx)) ? xaAllTparamsHasP(low, nth(0n, tpctx), nth(1n, tpctx)) : null)
      )
      : null
  );
}

/** Canonical form of a type symbol: lowercased, a type parameter erased to `any`. */
export function xaRecCanonSym(x: unknown, tpctx: unknown): unknown {
  if (((x === null) || al_eq(x, true))) {
    return x;
  } else {
    const low = stringDowncase(al_str(x));
    if (al_truthy(xaRecTparamP(low, tpctx))) {
      return sym("any");
    } else {
      return stringToSymbol(low);
    }
  }
}

/**
 * Canonical form of any type expression: records canonicalized (sorted fields, row erased to `&open`),
 * symbols lowercased, `(struct X)` unwrapped, quoted singletons kept, other applications mapped.
 */
export function xaRecCanon(typ: unknown, tpctx: unknown, depth: unknown): unknown {
  if (al_truthy(xaRecTypeP(typ))) {
    return xaRecCanonRec(typ, tpctx, (depth + 1n));
  } else if (symbolp(typ)) {
    return xaRecCanonSym(typ, tpctx);
  } else if ((pairp(typ) &&
    symbolp(head(typ)) &&
    al_truthy(xaRecSymIsP(head(typ), "quote")) &&
    pairp(tail(typ)))) {
    return [sym("quote"), xaRecLowSym(nth(1n, typ))];
  } else if ((pairp(typ) &&
    al_truthy(xaRecSymIsP(head(typ), "struct")) &&
    pairp(tail(typ)) &&
    symbolp(nth(1n, typ)))) {
    return xaRecCanonSym(nth(1n, typ), tpctx);
  } else if ((!(xaVecnParse(typ) === null))) {
    const pr = xaVecnParse(typ);
    if (al_equal(nth(0n, pr), "vec")) {
      return [
        xaRecLowSym(head(typ)),
        head(xaRecCanonList([nth(1n, pr)], tpctx, depth, null)),
        xaRecLowSymOr(nth(2n, pr))
      ];
    } else {
      return [xaRecLowSym(head(typ)), xaRecLowSymOr(nth(2n, pr))];
    }
  } else if ((pairp(typ) && al_truthy(xaProperListP(typ)))) {
    return xaRecCanonList(typ, tpctx, depth, null);
  } else {
    return typ;
  }
}

/**
 * A length argument kept verbatim (lowercased when it is a symbolic length parameter, never erased: the shared
 * length guard needs its name).
 */
export function xaRecLowSymOr(x: unknown): unknown {
  if (symbolp(x)) {
    return xaRecLowSym(x);
  } else {
    return x;
  }
}

/** Maps `xa-rec-canon` over the elements of a type application. */
export function xaRecCanonList(xs: unknown, tpctx: unknown, depth: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaRecCanonList(tail(xs), tpctx, depth, cons(xaRecCanon(head(xs), tpctx, depth), acc));
  }
}

/** Canonical field entries `(:k T)` / `(:k :opt T)` of a sorted field list. */
export function xaRecCanonFields(fields: unknown, tpctx: unknown, depth: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    const f = head(fields);
    const k = stringToSymbol(head(f));
    const ct = xaRecCanon(nth(2n, f), tpctx, depth);
    return xaRecCanonFields(tail(fields), tpctx, depth, cons((al_truthy(nth(1n, f)) ? [k, ct] : [k, sym(":opt"), ct]), acc));
  }
}

/**
 * Canonical form of one record type at nesting `depth`: `(record <sorted fields> [&open])`, uniqueness dropped
 * (ownership is tracked separately) and the row variable erased.
 */
export function xaRecCanonRec(typ: unknown, tpctx: unknown, depth: unknown): unknown {
  const _d = xaRecChkDepth(depth);
  const pr = xaRecParse(typ);
  const fs = xaRecCanonFields(xaRecPFields(pr), tpctx, depth, null);
  return cons(sym("record"), (al_truthy(xaRecPOpen(pr)) ? xaAppendFast(fs, [sym("&open")]) : fs));
}

/** Mono code `"rec:<canon>"` of a record type under normalization context `tpctx`. */
export function xaRecCode(typ: unknown, tpctx: unknown): unknown {
  return ("rec:" + formatSexp(xaRecCanonRec(typ, tpctx, 1n)));
}

/** True for a mono code naming a record (`"rec:<canon>"`). */
export function xaTypRecCodeP(c: unknown): unknown {
  return (stringp(c) ? ((al_len(c) >= 4n) ? stringEqAt(c, 0n, "rec:") : null) : null);
}

/** True for mono codes every map operation accepts: plain `"map"` and any record code (records are maps). */
export function xaTypMapLikeP(c: unknown): unknown {
  return (al_equal(c, "map") ? true : xaTypRecCodeP(c));
}

/** Canonical text of a record code (the part after `"rec:"`). */
export function xaRecCodeCanon(c: unknown): unknown {
  return al_sub(c, 4n, al_len(c));
}

/** True for a byte that ends a canonical token. */
export function xaRecRdDelimP(c: unknown): unknown {
  return (
    al_equal(c, 32n) ||
    (al_equal(c, 40n) || (al_equal(c, 41n) || (al_equal(c, 10n) || al_equal(c, 9n))))
  );
}

/** Index just past the token starting at `i` (a `|...|` token runs to its closing bar). */
export function xaRecRdTokEnd(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return n;
  } else if (al_truthy(xaRecRdDelimP(al_at(s, i)))) {
    return i;
  } else {
    return xaRecRdTokEnd(s, (i + 1n), n);
  }
}

/** Index just past the closing `|` of a barred symbol whose opening bar is at `i - 1`. */
export function xaRecRdBarEnd(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return n;
  } else if (al_equal(al_at(s, i), 124n)) {
    return (i + 1n);
  } else {
    return xaRecRdBarEnd(s, (i + 1n), n);
  }
}

/** True when token text is an optionally signed decimal integer. */
export function xaRecRdIntP(tk: unknown, i: unknown): unknown {
  if ((i >= al_len(tk))) {
    return al_bool((i > (al_equal(al_at(tk, 0n), 45n) ? 1n : 0n)));
  } else if ((al_equal(i, 0n) && al_equal(al_at(tk, 0n), 45n))) {
    return xaRecRdIntP(tk, 1n);
  } else if (((al_at(tk, i) >= 48n) && (al_at(tk, i) <= 57n))) {
    return xaRecRdIntP(tk, (i + 1n));
  } else {
    return null;
  }
}

/** Datum of one canonical token: an integer, `nil`, `t`, or a symbol. */
export function xaRecRdAtom(tk: unknown): unknown {
  if (al_equal(tk, "nil")) {
    return null;
  } else if (al_equal(tk, "t")) {
    return true;
  } else if (al_truthy(xaRecRdIntP(tk, 0n))) {
    if (al_equal(al_at(tk, 0n), 45n)) {
      return (0n - xaParseUintStr(al_sub(tk, 1n, al_len(tk)), 0n, 0n));
    } else {
      return xaParseUintStr(tk, 0n, 0n);
    }
  } else {
    return stringToSymbol(tk);
  }
}

/** Reads the token at `i` into `(datum . next-index)`, handling `|...|` symbols. */
export function xaRecRdToken(s: unknown, i: unknown, n: unknown): unknown {
  if (al_equal(al_at(s, i), 124n)) {
    const e = xaRecRdBarEnd(s, (i + 1n), n);
    return cons(stringToSymbol(al_sub(s, (i + 1n), (e - 1n))), e);
  } else {
    const e = xaRecRdTokEnd(s, i, n);
    return cons(xaRecRdAtom(al_sub(s, i, e)), e);
  }
}

/**
 * Explicit-stack reader of a canonical type string printed by `format-sexp` (lists, symbols, integers and
 * `'sym` singletons): `cur` is the reversed current list and `stk` the enclosing ones.
 */
export function xaRecRdLoop(s: unknown, i: unknown, n: unknown, cur: unknown, stk: unknown): unknown {
  if ((i >= n)) {
    return head(cur);
  } else if (al_truthy(xaRecRdDelimP(al_at(s, i)))) {
    if (al_equal(al_at(s, i), 40n)) {
      return xaRecRdLoop(s, (i + 1n), n, null, cons(cur, stk));
    } else if (al_equal(al_at(s, i), 41n)) {
      return xaRecRdLoop(s, (i + 1n), n, cons(reverse(cur), head(stk)), tail(stk));
    } else {
      return xaRecRdLoop(s, (i + 1n), n, cur, stk);
    }
  } else if (al_equal(al_at(s, i), 39n)) {
    const tr = xaRecRdToken(s, (i + 1n), n);
    return xaRecRdLoop(s, tail(tr), n, cons([sym("quote"), head(tr)], cur), stk);
  } else {
    const tr = xaRecRdToken(s, i, n);
    return xaRecRdLoop(s, tail(tr), n, cons(head(tr), cur), stk);
  }
}

/** Canonical record tree `(record ...)` of a record mono code. */
export function xaRecCodeTree(c: unknown): unknown {
  const s = xaRecCodeCanon(c);
  return xaRecRdLoop(s, 0n, al_len(s), null, null);
}

/**
 * Mono code of a canonical field type: records become their own `"rec:"` code, everything else normalizes
 * through `xa-norm-type-in` without a declaration table (canonical types carry no aliases or parameters).
 */
export function xaRecFieldCode(ct: unknown): unknown {
  return xaNormTypeIn(ct, null, null, xaRecLenNames([ct], null), null);
}

/**
 * Set of the symbolic length names a canonical type mentions (every length slot of a length-indexed vector),
 * declared for `xa-norm-type-in` so a field's `(f64-vec n)` keeps its shared-length descriptor.
 */
export function xaRecLenNames(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else if ((pairp(head(stk)) === null)) {
    return xaRecLenNames(tail(stk), acc);
  } else {
    const x = head(stk);
    const pr = xaVecnParse(x);
    const nm = ((pr === null) ? null : xaVecnLenSymName(nth(2n, pr)));
    return xaRecLenNames(xaRevPrependSafe(x, tail(stk)), ((nm === null) ? acc : xaAvlPut(nm, true, acc)));
  }
}

/**
 * FNV-1a 32-bit hash of string `s` from byte `i`, in pure fixnum arithmetic (no runtime hash builtin is
 * involved, so cold bootstrap is unaffected).
 */
export function xaRecFnv32Loop(s: unknown, i: unknown, h: unknown): unknown {
  if ((i >= al_len(s))) {
    return h;
  } else {
    return xaRecFnv32Loop(s, (i + 1n), (((h ^ al_at(s, i)) * 16777619n) & 4294967295n));
  }
}

/** FNV-1a 32 of `s`. */
export function xaRecFnv32(s: unknown): unknown {
  return xaRecFnv32Loop(s, 0n, 2166136261n);
}

/** Lowercase hex digit of nibble `d`. */
export function xaRecHexDigit(d: unknown): unknown {
  if ((d < 10n)) {
    return al_str(d);
  } else {
    return al_sub("abcdef", (d - 10n), (d - 9n));
  }
}

/** Eight lowercase hex digits of a 32-bit value. */
export function xaRecHex8(h: unknown, i: unknown, acc: unknown): unknown {
  if ((i >= 8n)) {
    return acc;
  } else {
    return xaRecHex8((h >> 4n), (i + 1n), (xaRecHexDigit((h & 15n)) + acc));
  }
}

/** Default unit-local predicate name `__xa_recg_<8 hex FNV-1a of canon>` of a record code. */
export function xaRecDefaultPredName(c: unknown): unknown {
  return ("__xa_recg_" + xaRecHex8(xaRecFnv32(xaRecCodeCanon(c)), 0n, ""));
}

/**
 * Predicate name of record code `c` in this unit: the collision-resolved name `xa-rec-cmod-add-preds` recorded in
 * the struct-type table, else the default name.
 */
export function xaRecPredName(c: unknown, cmod: unknown): unknown {
  const tt = ((cmod === null) ? null : xaCmodTyptbl(cmod));
  const st = ((tt === null) ? null : head(tail(tt)));
  const hit = ((st === null) ? null : xaSbGetVal((" ?recg:" + c), st));
  if (stringp(hit)) {
    return hit;
  } else {
    return xaRecDefaultPredName(c);
  }
}

/**
 * Guard of one field value bound to `__air_rv`, or nil when the field type carries no runtime check. Mode
 * `'inline` (lambda guards, built before module lowering) expands nested records inline; mode `'cmod` calls the
 * unit's predicates for nested records.
 */
export function xaRecFieldGuard(fc: unknown, mode: unknown, ctx: unknown): unknown {
  if ((al_equal(fc, 0n) || (fc === null) || al_equal(fc, "bool"))) {
    return null;
  } else if (al_eq(mode, sym("inline"))) {
    return xaInlineTypeGuardCore(sym("__air_rv"), fc, ctx);
  } else {
    return al_or(
      xaAirLCmodStructGuardExpr(sym("__air_rv"), fc, ctx),
      () => xaAirLCmodMemberGuardExpr(sym("__air_rv"), fc, ctx)
    );
  }
}

/** `(let ((__air_rv (__xa_b_map-get v 'k))) g)`: reads field `k` once for its value guard. */
export function xaRecFieldRead(v: unknown, qk: unknown, g: unknown): unknown {
  return [sym("let"), [[sym("__air_rv"), [sym("__xa_b_map-get"), v, qk]]], g];
}

/**
 * Builds the conjuncts of a record guard over `v` for the sorted canonical fields, then the closed-record
 * exactness test; `nreq` counts required keys and `opts` collects optional quoted keys.
 */
export function xaRecGuardFields(fields: unknown, v: unknown, mode: unknown, ctx: unknown, acc: unknown, nreq: unknown, opts: unknown, openP: unknown): unknown {
  if ((fields === null)) {
    return reverse((al_truthy(openP) ? acc : cons(xaRecExactGuard(v, nreq, opts), acc)));
  } else {
    const f = head(fields);
    const qk = [sym("quote"), stringToSymbol(head(f))];
    const req = nth(1n, f);
    const g = xaRecFieldGuard(xaRecFieldCode(nth(2n, f)), mode, ctx);
    if (al_truthy(req)) {
      return xaRecGuardFields(tail(fields), v, mode, ctx, (
        (g === null)
          ? cons([sym("__xa_b_map-has"), v, qk], acc)
          : cons(xaRecFieldRead(v, qk, g), cons([sym("__xa_b_map-has"), v, qk], acc))
      ), (nreq + 1n), opts, openP);
    } else {
      return xaRecGuardFields(tail(fields), v, mode, ctx, (
        (g === null)
          ? acc
          : cons([sym("if"), [sym("__xa_b_map-has"), v, qk], xaRecFieldRead(v, qk, g), true], acc)
      ), nreq, cons(qk, opts), openP);
    }
  }
}

/** Exactness conjunct of a closed record: the map holds exactly the required keys plus the present optional ones. */
export function xaRecExactGuard(v: unknown, nreq: unknown, opts: unknown): unknown {
  return [sym("__xa_b_fx="), [sym("__xa_b_map-len"), v], xaRecExactCount(v, nreq, opts)];
}

/** Expected `map-len` expression: `nreq` plus one for every present optional key. */
export function xaRecExactCount(v: unknown, acc: unknown, opts: unknown): unknown {
  if ((opts === null)) {
    return acc;
  } else {
    return xaRecExactCount(v, [sym("__xa_b_fx+"), acc, [sym("if"), [sym("__xa_b_map-has"), v, head(opts)], 1n, 0n]], tail(opts));
  }
}

/**
 * Mono-pass type of `(get r ':k)` on a record-coded `r`: the field's code when it is a required singleton symbol
 * or closed symbol union (what Wave-T12 exhaustive `case` reads), else `0`. Other field codes are not trusted
 * here, since `-O2` reads mono types and an unguarded binder could hold an unvalidated map under
 * `--no-typecheck`; symbol types enable no unchecked operation.
 */
export function xaRecMonoGet(c: unknown, k: unknown): unknown {
  if ((xaTypRecCodeP(c) === null)) {
    return 0n;
  } else {
    const f = xaRecFieldOf(xaRecCodeFields(c), k);
    if (((f === null) || (nth(1n, f) === null))) {
      return 0n;
    } else {
      const fc = xaRecFieldCode(nth(2n, f));
      if ((xaSymMembersMono(fc) === null)) {
        return 0n;
      } else {
        return fc;
      }
    }
  }
}

/** Field of key `k` in a parsed field list, or nil. */
export function xaRecFieldOf(fields: unknown, k: unknown): unknown {
  if ((fields === null)) {
    return null;
  } else if (al_equal(head(head(fields)), k)) {
    return head(fields);
  } else {
    return xaRecFieldOf(tail(fields), k);
  }
}

/** Parsed field list `((key req canonT) ...)` of a record code (already sorted canonically). */
export function xaRecCodeFields(c: unknown): unknown {
  return xaRecPFields(xaRecParse(xaRecCodeTree(c)));
}

/** Open flag of a record code. */
export function xaRecCodeOpenP(c: unknown): unknown {
  return xaRecPOpen(xaRecParse(xaRecCodeTree(c)));
}

/**
 * Runtime guard AST of record code `c` over variable `v` (Section 4.6): `mapp`, each required key present with
 * a valid value, each present optional key valid, and exactness for closed records. Only shadow-proof
 * `__xa_b_*` aliases and the reserved `__air_rv` temporary are referenced.
 */
export function xaRecGuardAst(v: unknown, c: unknown, mode: unknown, ctx: unknown): unknown {
  const pr = xaRecParse(xaRecCodeTree(c));
  return cons(
    sym("and"),
    cons(
      [sym("__xa_b_mapp"), v],
      xaRecGuardFields(xaRecPFields(pr), v, mode, ctx, null, 0n, null, xaRecPOpen(pr))
    )
  );
}

/** Parameter or field guard of record code `c` in a lowered unit: one call to the unit's predicate. */
export function xaRecPredCall(v: unknown, c: unknown, cmod: unknown): unknown {
  return [stringToSymbol(xaRecPredName(c, cmod)), v];
}

/**
 * Pushes every record code reachable inside a mono code (`"rec:"`, `"opt:rec:"`, unions, nullable descriptors)
 * onto worklist `stk`.
 */
export function xaRecCodesPush(c: unknown, stk: unknown): unknown {
  if (al_truthy(xaTypRecCodeP(c))) {
    return cons(c, stk);
  } else if ((stringp(c) && (al_len(c) >= 8n) && al_truthy(stringEqAt(c, 0n, "opt:rec:")))) {
    return cons(al_sub(c, 4n, al_len(c)), stk);
  } else if ((pairp(c) && (al_eq(head(c), sym("or")) || al_eq(head(c), sym("or-inf"))))) {
    if (al_truthy(xaProperListP(tail(c)))) {
      return xaRecCodesPushList(tail(c), stk);
    } else {
      return stk;
    }
  } else if ((pairp(c) && al_eq(head(c), sym("opt")))) {
    const d = tail(c);
    if ((pairp(d) && (tail(d) === null) && (!symbolp(head(d))))) {
      return xaRecCodesPush(head(d), stk);
    } else {
      return xaRecCodesPush(d, stk);
    }
  } else {
    return stk;
  }
}

/** `xa-rec-codes-push` over a list of mono codes. */
export function xaRecCodesPushList(cs: unknown, stk: unknown): unknown {
  if ((cs === null)) {
    return stk;
  } else {
    return xaRecCodesPushList(tail(cs), xaRecCodesPush(head(cs), stk));
  }
}

/** Pushes the record codes of every field type of record code `c`. */
export function xaRecCodesPushFields(fields: unknown, stk: unknown): unknown {
  if ((fields === null)) {
    return stk;
  } else {
    return xaRecCodesPushFields(tail(fields), xaRecCodesPush(xaRecFieldCode(nth(2n, head(fields))), stk));
  }
}

/** Closes a worklist of record codes under nested field records, returning the distinct codes in a set. */
export function xaRecCodesClose(stk: unknown, seen: unknown): unknown {
  if ((stk === null)) {
    return seen;
  } else if ((!(xaSbHasP(head(stk), seen) === null))) {
    return xaRecCodesClose(tail(stk), seen);
  } else {
    return xaRecCodesClose(xaRecCodesPushFields(xaRecCodeFields(head(stk)), tail(stk)), xaAvlPut(head(stk), true, seen));
  }
}

/** Pushes the record codes of every signature `(ptypes . rtype)` of the named functions. */
export function xaRecSigCodes(names: unknown, ft: unknown, stk: unknown): unknown {
  if ((names === null)) {
    return stk;
  } else {
    const hit = xaSbGetVal(head(names), ft);
    return xaRecSigCodes(tail(names), ft, (
      pairp(hit)
        ? xaRecCodesPush(tail(hit), (al_truthy(xaProperListP(head(hit))) ? xaRecCodesPushList(head(hit), stk) : stk))
        : stk
    ));
  }
}

/** Inserts string `s` into sorted list `xs`. */
export function xaRecInsertStr(s: unknown, xs: unknown, pre: unknown): unknown {
  if ((xs === null)) {
    return xaRevPrepend(pre, [s]);
  } else if (al_truthy(xaRecStrLt(s, head(xs)))) {
    return xaRevPrepend(pre, cons(s, xs));
  } else {
    return xaRecInsertStr(s, tail(xs), cons(head(xs), pre));
  }
}

/** Sorts a list of strings. */
export function xaRecSortStrs(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaRecSortStrs(tail(xs), xaRecInsertStr(head(xs), acc, null));
  }
}

/**
 * Assigns unit-local predicate names to sorted codes: the default FNV name, with a `_2`, `_3` ... suffix when an
 * earlier code (in sorted order) already took it. Returns `(name-table . names-in-order)`.
 */
export function xaRecAssignNames(codes: unknown, used: unknown, st: unknown, acc: unknown): unknown {
  if ((codes === null)) {
    return cons(st, reverse(acc));
  } else {
    const base = xaRecDefaultPredName(head(codes));
    const nm = xaRecUniqueName(base, used, 2n);
    return xaRecAssignNames(tail(codes), xaAvlPut(nm, true, used), xaSbPut((" ?recg:" + head(codes)), nm, st), cons(nm, acc));
  }
}

/** First of `base`, `base_2`, `base_3` ... not yet in `used`. */
export function xaRecUniqueName(base: unknown, used: unknown, i: unknown): unknown {
  const nm = (al_equal(i, 2n) ? base : (base + ("_" + al_str((i - 1n)))));
  if ((xaSbHasP(nm, used) === null)) {
    return nm;
  } else {
    return xaRecUniqueName(base, used, (i + 1n));
  }
}

/** Builds the predicate function records `(id arity (v) (guard))` of the codes, keyed by name into `funs`. */
export function xaRecPredFrecs(codes: unknown, names: unknown, cmod: unknown, funs: unknown, locs: unknown): unknown {
  if ((codes === null)) {
    return cons(funs, locs);
  } else {
    const frec = [0n, 1n, [sym("v")], [xaRecGuardAst(sym("v"), head(codes), sym("cmod"), cmod)]];
    return xaRecPredFrecs(tail(codes), tail(names), cmod, xaSbPut(head(names), frec, funs), xaSbPut(head(names), true, locs));
  }
}

/**
 * Adds one pure, unit-local predicate definition `__xa_recg_<h>` per distinct record code reachable from the
 * unit's function signatures (struct constructors included), so record parameter, return and nested field
 * guards are single calls. Predicates take one untyped parameter, carry no capability and are never exported.
 */
export function xaRecCmodAddPreds(cmod: unknown): unknown {
  const tt = xaCmodTyptbl(cmod);
  const ft = ((tt === null) ? null : head(tt));
  const names = xaCmodXcmfunord(cmod);
  const stk = ((ft === null) ? null : xaRecSigCodes(names, ft, null));
  if ((stk === null)) {
    return cmod;
  } else {
    const set_2 = xaRecCodesClose(stk, null);
    const codes = xaRecSortStrs(mapKeys(set_2), null);
    const st0 = ((tt === null) ? new Map() : head(tail(tt)));
    const an = xaRecAssignNames(codes, null, ((st0 === null) ? new Map() : st0), null);
    const cmod1 = xaCmodSetTyptbl(cmod, [ft, head(an)]);
    const fr = xaRecPredFrecs(codes, tail(an), cmod1, xaCmodXcmfuns(cmod1), xaCmodXcmlocals(cmod1));
    const v = tail(tail(tail(cmod1)));
    return xaCmodWithV(
      cmod1,
      mapPut(mapPut(mapPut(v, 0n, head(fr)), 1n, xaAppendFast(names, tail(an))), 15n, tail(fr))
    );
  }
}

/**
 * Symbolic-length occurrences `(expr name nullable)` of the fields of record code `pt` read from `base` (Wave-T12
 * shared lengths across parameters and record fields). Nested records are walked with an explicit worklist; a
 * field below an optional key or a nullable record is read nil-tolerantly and is itself nullable.
 */
export function xaRecLenOccs(base: unknown, pt: unknown): unknown {
  if (al_truthy(xaTypRecCodeP(pt))) {
    return xaRecLenOccsLoop([[xaRecCodeFields(pt), base, null]], null);
  } else if ((stringp(pt) && (al_len(pt) >= 8n) && al_truthy(stringEqAt(pt, 0n, "opt:rec:")))) {
    return xaRecLenOccsLoop([[xaRecCodeFields(al_sub(pt, 4n, al_len(pt))), base, true]], null);
  } else {
    return null;
  }
}

/** Worker of `xa-rec-len-occs` over `(fields base ancestor-optional)` items. */
export function xaRecLenOccsLoop(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return reverse(acc);
  } else if ((nth(0n, head(stk)) === null)) {
    return xaRecLenOccsLoop(tail(stk), acc);
  } else {
    const it = head(stk);
    const f = head(nth(0n, it));
    const base = nth(1n, it);
    const anc = nth(2n, it);
    const qk = [sym("quote"), stringToSymbol(head(f))];
    const rd = (
      al_truthy(anc)
        ? [sym("if"), [sym("__xa_b_null"), base], null, [sym("__xa_b_map-get"), base, qk]]
        : [sym("__xa_b_map-get"), base, qk]
    );
    const fc = xaRecFieldCode(nth(2n, f));
    const opt = (
      al_truthy(anc)
        ? anc
        : (
          (nth(1n, f) === null)
            ? true
            : (stringp(fc) ? ((al_len(fc) >= 4n) ? stringEqAt(fc, 0n, "opt:") : null) : null)
        )
    );
    const rest = cons([tail(nth(0n, it)), base, anc], tail(stk));
    const nm = xaVecnPtypeSym(fc);
    if ((!(nm === null))) {
      return xaRecLenOccsLoop(rest, cons([rd, nm, opt], acc));
    } else if (al_truthy(xaTypRecCodeP(fc))) {
      return xaRecLenOccsLoop(cons([xaRecCodeFields(fc), rd, opt], rest), acc);
    } else if ((stringp(fc) && (al_len(fc) >= 8n) && al_truthy(stringEqAt(fc, 0n, "opt:rec:")))) {
      return xaRecLenOccsLoop(cons([xaRecCodeFields(al_sub(fc, 4n, al_len(fc))), rd, true], rest), acc);
    } else {
      return xaRecLenOccsLoop(rest, acc);
    }
  }
}

/**
 * Pushes a record form's items onto the vecn role-scan worklist: field types as value types, the row variable after
 * `&open` tagged `'row`, so one signature cannot use a header name both as a row variable and as a type.
 */
export function xaRecRolesPush(items: unknown, rem: unknown): unknown {
  if ((pairp(items) === null)) {
    return rem;
  } else if ((symbolp(head(items)) &&
    (!(head(items) === null)) &&
    al_equal(stringDowncase(al_str(head(items))), "&open"))) {
    if ((pairp(tail(items)) && symbolp(head(tail(items))))) {
      return cons(cons(head(tail(items)), sym("row")), rem);
    } else {
      return rem;
    }
  } else if ((pairp(head(items)) && al_truthy(xaProperListP(head(items))) && pairp(tail(head(items))))) {
    return xaRecRolesPush(tail(items), cons(cons(xaRecListLast(head(items)), null), rem));
  } else {
    return xaRecRolesPush(tail(items), rem);
  }
}

/** Last element of a non-empty proper list. */
export function xaRecListLast(xs: unknown): unknown {
  if ((tail(xs) === null)) {
    return head(xs);
  } else {
    return xaRecListLast(tail(xs));
  }
}

/**
 * Raises when a header name is used both as a row variable (`" row:<n>"` entries of the role scan) and as a value
 * type or a vector length in one signature.
 */
export function xaRecChkRowRoles(keys: unknown, lens: unknown, vals: unknown, fname: unknown): unknown {
  if ((keys === null)) {
    return true;
  } else if (((al_len(head(keys)) >= 5n) && al_truthy(stringEqAt(head(keys), 0n, " row:")))) {
    const nm = al_sub(head(keys), 5n, al_len(head(keys)));
    if ((al_truthy(xaSbHasP(nm, vals)) || al_truthy(xaSbHasP(nm, lens)))) {
      throw new Error(("Type error in " + (al_str(fname) + (": " + (nm + " cannot be both a row variable and a type")))));
    } else {
      return xaRecChkRowRoles(tail(keys), lens, vals, fname);
    }
  } else {
    return xaRecChkRowRoles(tail(keys), lens, vals, fname);
  }
}

/**
 * Bounded scan for a `record` / `!record` head anywhere in the forms, the fast-path gate of the record hooks
 * (like `xa-ta-has-alias-p` for aliases); past the node budget it answers t, which only costs speed.
 */
export function xaRecFormsUseP(forms: unknown): unknown {
  return xaRecFormsUseLoop([forms], 0n);
}

/** Worker of `xa-rec-forms-use-p`. */
export function xaRecFormsUseLoop(stk: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else if ((n > 2000000n)) {
    return true;
  } else {
    const x = head(stk);
    if ((symbolp(x) && (!(x === null)))) {
      if (al_truthy(xaStrIn(stringDowncase(al_str(x)), "record", "!record"))) {
        return true;
      } else {
        return xaRecFormsUseLoop(tail(stk), (n + 1n));
      }
    } else if (pairp(x)) {
      return xaRecFormsUseLoop(cons(head(x), cons(tail(x), tail(stk))), (n + 1n));
    } else {
      return xaRecFormsUseLoop(tail(stk), (n + 1n));
    }
  }
}

/** True for a quoted keyword literal `':k`, the only key spelling record literal inference accepts. */
export function xaRecKwLitP(x: unknown): unknown {
  return (
    pairp(x)
      ? (
        al_truthy(xaRecSymIsP(head(x), "quote"))
          ? (
            pairp(tail(x)) &&
            (al_bool((tail(tail(x)) === null)) && al_bool((!(xaRecKwName(nth(1n, x)) === null))))
          )
          : null
      )
      : null
  );
}

/**
 * True for an expanded keyword-key map literal step `(map-put m ':k v)` (the reader expands `(map ':k v ...)` into
 * a `map-put` chain), so the pre-scans route the unit through the generic checker that infers literal records.
 */
export function xaRecKwPutP(hn: unknown, args: unknown): unknown {
  return (
    al_equal(hn, "map-put")
      ? (pairp(args) ? (pairp(tail(args)) ? xaRecKwLitP(nth(1n, args)) : null) : null)
      : null
  );
}

/**
 * Rejects a declared type name that starts with a space: `|...|` symbols can spell one, and names starting with
 * `" rec"` are reserved for the checker's record encoding.
 */
export function xaRecChkDeclName(nm: unknown): unknown {
  if ((stringp(nm) && (al_len(nm) > 0n) && al_equal(al_at(nm, 0n), 32n))) {
    throw new Error(("Type error: type name |" + (nm + "| is reserved: names may not start with a space")));
  } else {
    return true;
  }
}

/** Raw field types of a record form, in canonical order (used by the surface walkers). */
export function xaRecRawFieldTypes(typ: unknown): unknown {
  return xaRecRawFieldTypesLoop(xaRecPFields(xaRecParse(typ)), null);
}

/** Worker of `xa-rec-raw-field-types`. */
export function xaRecRawFieldTypesLoop(fields: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    return xaRecRawFieldTypesLoop(tail(fields), cons(nth(2n, head(fields)), acc));
  }
}

/**
 * Interface spelling of a raw type: every record form inside it gets its fields sorted by key (row variable and
 * field spellings kept), so reordering a record's fields in the source leaves the export interface text unchanged.
 */
export function xaRecSortRaw(typ: unknown): unknown {
  if (al_truthy(xaRecTypeP(typ))) {
    const pr = xaRecParse(typ);
    return cons(
      head(typ),
      xaAppendFast(
        xaRecSortRawFields(xaRecPFields(pr), null),
        ((!(xaRecPRow(pr) === null)) ? [sym("&open"), stringToSymbol(xaRecPRow(pr))] : (al_truthy(xaRecPOpen(pr)) ? [sym("&open")] : null))
      )
    );
  } else if ((pairp(typ) && al_truthy(xaProperListP(typ)) && (!(al_truthy(xaRecSymIsP(head(typ), "quote")))))) {
    return xaRecSortRawList(typ, null);
  } else {
    return typ;
  }
}

/** Maps `xa-rec-sort-raw` over a type application. */
export function xaRecSortRawList(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaRecSortRawList(tail(xs), cons(xaRecSortRaw(head(xs)), acc));
  }
}

/** Sorted raw field entries of a parsed record. */
export function xaRecSortRawFields(fields: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    const f = head(fields);
    const k = stringToSymbol(head(f));
    const rt = xaRecSortRaw(nth(2n, f));
    return xaRecSortRawFields(tail(fields), cons((al_truthy(nth(1n, f)) ? [k, rt] : [k, sym(":opt"), rt]), acc));
  }
}

/** Interface parameter list with record types in sorted spelling (`xa-rec-sort-raw`); markers kept verbatim. */
export function xaRecSortRawParams(ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else if ((pairp(ps) === null)) {
    return xaRevPrepend(acc, ps);
  } else if ((pairp(head(ps)) && pairp(tail(head(ps))))) {
    return xaRecSortRawParams(tail(ps), cons(cons(head(head(ps)), cons(xaRecSortRaw(nth(1n, head(ps))), tail(tail(head(ps))))), acc));
  } else {
    return xaRecSortRawParams(tail(ps), cons(head(ps), acc));
  }
}

/**
 * Collects the unit's record-valued aliases `(type Name (record ...))` (and plain aliases of them) into a table
 * name -> record form, so the refinement desugar can read a parameter typed `Config` as its record. A
 * parameterized alias `(type (Cfg a) T)` records `(" ?palias" params T)`, instantiated at each `(Cfg X)` use.
 */
export function xaRecCollectAliases(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(stringDowncase(al_str(head(f))), "type") &&
      al_truthy(xaProperListP(f)) &&
      al_equal(xaListLen(f), 3n))) {
      return xaRecCollectAliases(tail(forms), xaRecAliasEntry(nth(1n, f), nth(2n, f), acc));
    } else {
      return xaRecCollectAliases(tail(forms), acc);
    }
  }
}

/**
 * Adds one `type` declaration (header `hdr`, target `tgt`) to the record alias table when it can denote a
 * record: a plain alias of a record form or a name, or a parameterized alias of a record form, name or application.
 */
export function xaRecAliasEntry(hdr: unknown, tgt: unknown, acc: unknown): unknown {
  if ((symbolp(hdr) &&
    (!(hdr === null)) &&
    (al_truthy(xaRecTypeP(tgt)) || (symbolp(tgt) && (!(tgt === null)))))) {
    return xaAvlPut(stringDowncase(al_str(hdr)), tgt, acc);
  } else if ((pairp(hdr) &&
    al_truthy(xaProperListP(hdr)) &&
    symbolp(head(hdr)) &&
    (!(head(hdr) === null)) &&
    pairp(tail(hdr)) &&
    (al_truthy(xaRecTypeP(tgt)) ||
      (symbolp(tgt) && (!(tgt === null))) ||
      (pairp(tgt) && al_truthy(xaProperListP(tgt)))))) {
    return xaAvlPut(stringDowncase(al_str(head(hdr))), [" ?palias", xaRecHdrParams(tail(hdr), null), tgt], acc);
  } else {
    return acc;
  }
}

/** Lowercased parameter names of a parameterized alias header (a constrained `(a Trait)` parameter by its name). */
export function xaRecHdrParams(ps: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return reverse(acc);
  } else if ((pairp(head(ps)) && symbolp(head(head(ps))))) {
    return xaRecHdrParams(tail(ps), cons(stringDowncase(al_str(head(head(ps)))), acc));
  } else if (symbolp(head(ps))) {
    return xaRecHdrParams(tail(ps), cons(stringDowncase(al_str(head(ps))), acc));
  } else {
    return xaRecHdrParams(tail(ps), cons("", acc));
  }
}

/**
 * Record form a raw annotation denotes for refinement purposes: the form itself, or the target of a
 * record-valued alias; nil otherwise.
 */
export function xaRecRefineTarget(rawt: unknown, ratab: unknown): unknown {
  return xaRecRefineTargetLoop(rawt, ratab, 0n);
}

/**
 * Follows plain alias chains (`(type Cfg2 Cfg1)`) and parameterized alias applications (`(Cfg str)`, its
 * parameters substituted) up to 16 hops to the record form they name, else nil.
 */
export function xaRecRefineTargetLoop(x: unknown, ratab: unknown, n: unknown): unknown {
  if (al_truthy(xaRecTypeP(x))) {
    return x;
  } else if (((ratab === null) || (n >= 16n))) {
    return null;
  } else if ((symbolp(x) && (!(x === null)))) {
    const e = xaSbGetVal(stringDowncase(al_str(x)), ratab);
    if (al_truthy(xaRecPaliasP(e))) {
      return null;
    } else {
      return xaRecRefineTargetLoop(e, ratab, (n + 1n));
    }
  } else if ((pairp(x) && al_truthy(xaProperListP(x)) && symbolp(head(x)) && (!(head(x) === null)))) {
    return xaRecRefineTargetLoop(xaRecPaliasApp(xaSbGetVal(stringDowncase(al_str(head(x))), ratab), tail(x)), ratab, (n + 1n));
  } else {
    return null;
  }
}

/** True for a parameterized alias entry of the record alias table. */
export function xaRecPaliasP(e: unknown): unknown {
  return (pairp(e) && al_equal(head(e), " ?palias"));
}

/**
 * Body of parameterized alias entry `e` instantiated with type arguments `args`, or nil when `e` is no such
 * entry or the arity differs.
 */
export function xaRecPaliasApp(e: unknown, args: unknown): unknown {
  if ((al_truthy(xaRecPaliasP(e)) && al_equal(xaListLen(nth(1n, e)), xaListLen(args)))) {
    return xaRecPsubst(nth(2n, e), xaRecZipEnv(nth(1n, e), args, null));
  } else {
    return null;
  }
}

/** Lookup table parameter name -> type argument. */
export function xaRecZipEnv(ps: unknown, args: unknown, acc: unknown): unknown {
  if (((ps === null) || (args === null))) {
    return acc;
  } else {
    return xaRecZipEnv(tail(ps), tail(args), xaAvlPut(head(ps), head(args), acc));
  }
}

/**
 * Raw type `x` with every parameter symbol bound in `env` replaced by its argument (a row name after `&open`
 * stays verbatim, so the record form always parses).
 */
export function xaRecPsubst(x: unknown, env: unknown): unknown {
  if ((symbolp(x) &&
    (!(x === null)) &&
    (!(al_eq(x, true))) &&
    (!(xaSbHasP(stringDowncase(al_str(x)), env) === null)))) {
    return xaSbGetVal(stringDowncase(al_str(x)), env);
  } else if ((pairp(x) && al_truthy(xaProperListP(x)))) {
    return xaRecPsubstList(x, env, null);
  } else {
    return x;
  }
}

/** Maps `xa-rec-psubst` over the elements of a raw type application. */
export function xaRecPsubstList(xs: unknown, env: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if (al_truthy(xaRecSymIsP(head(xs), "&open"))) {
    return xaRevPrepend(acc, xs);
  } else {
    return xaRecPsubstList(tail(xs), env, cons(xaRecPsubst(head(xs), env), acc));
  }
}

/**
 * Base spelling of a raw type for the record refinement lowering: an inline refinement `(i64 p (> p 0))` on a
 * record field (at any record depth, also under `(? ...)`) is replaced by its base, its predicate going to the
 * synthesized contract; every other type is kept verbatim.
 */
export function xaRecStripRef(typ: unknown, tnames: unknown, tpset: unknown): unknown {
  const uw = xaRefUnwrapOpt(typ, 0n);
  if (al_equal(tail(uw), 0n)) {
    return xaRecStripRefCore(typ, tnames, tpset);
  } else {
    return xaRefRewrapOpt(xaRecStripRefCore(head(uw), tnames, tpset), tail(uw));
  }
}

/** `xa-rec-strip-ref` of a type with its `(? ...)` wrappers already peeled. */
export function xaRecStripRefCore(typ: unknown, tnames: unknown, tpset: unknown): unknown {
  if (al_truthy(xaRecTypeP(typ))) {
    return cons(head(typ), xaRecStripRefItems(tail(typ), tnames, tpset, null));
  } else if (al_equal(xaRefSpecKind(typ, tnames, tpset), 2n)) {
    return head(typ);
  } else {
    return typ;
  }
}

/** Strips the field types of a record form's items (`(:k T)`, `(:k :opt T)`), keeping `&open` and its row. */
export function xaRecStripRefItems(items: unknown, tnames: unknown, tpset: unknown, acc: unknown): unknown {
  if ((pairp(items) === null)) {
    return xaRevPrepend(acc, items);
  } else if (al_truthy(xaRecSymIsP(head(items), "&open"))) {
    return xaRevPrepend(acc, items);
  } else if ((pairp(head(items)) &&
    al_truthy(xaProperListP(head(items))) &&
    al_equal(xaListLen(head(items)), 2n))) {
    return xaRecStripRefItems(tail(items), tnames, tpset, cons([head(head(items)), xaRecStripRef(nth(1n, head(items)), tnames, tpset)], acc));
  } else if ((pairp(head(items)) &&
    al_truthy(xaProperListP(head(items))) &&
    al_equal(xaListLen(head(items)), 3n))) {
    return xaRecStripRefItems(tail(items), tnames, tpset, cons(
      [head(head(items)), nth(1n, head(items)), xaRecStripRef(nth(2n, head(items)), tnames, tpset)],
      acc
    ));
  } else {
    return xaRecStripRefItems(tail(items), tnames, tpset, cons(head(items), acc));
  }
}

/**
 * Fresh local naming a field read below value `to`: distinct from every enclosing one (it extends `to`'s own
 * name), so a nested `null` / `has` test narrows a variable, never a `map-get` expression.
 */
export function xaRecRfVar(to: unknown): unknown {
  if ((symbolp(to) && (!(to === null)) && al_truthy(xaRefPrefixP(al_str(to), "__xa_rf")))) {
    return stringToSymbol((al_str(to) + "_"));
  } else {
    return stringToSymbol("__xa_rf");
  }
}

/**
 * Conjoins the field predicates of a record over local `to`. Each field is read with the shadow-proof
 * `__xa_b_map-get` into a fresh `let` local the field predicate tests; an optional field only checks when its
 * key is present (`(or (not (__xa_b_map-has to ...)) pred)`, which narrows `to`), so an absent field never traps.
 */
export function xaRecRefineFields(fields: unknown, to: unknown, rtab: unknown, tnames: unknown, tpset: unknown, ctx: unknown, ratab: unknown, depth: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return acc;
  } else {
    const f = head(fields);
    const qk = [sym("quote"), stringToSymbol(head(f))];
    const v = xaRecRfVar(to);
    const p0 = xaRecRefineOne(nth(2n, f), v, rtab, tnames, tpset, ctx, ratab, depth);
    const p = ((p0 === null) ? null : [sym("let"), [[v, [sym("__xa_b_map-get"), to, qk]]], p0]);
    const gp = ((p === null) ? null : (al_truthy(nth(1n, f)) ? p : [sym("or"), [sym("__xa_b_not"), [sym("__xa_b_map-has"), to, qk]], p]));
    return xaRecRefineFields(tail(fields), to, rtab, tnames, tpset, ctx, ratab, depth, xaRefConj(acc, gp));
  }
}

/**
 * Predicate a field type contributes over `to`: a nested record recurses (bounded by the depth limit), any
 * other type goes through the ordinary refinement split `xa-ref-type-pred`.
 */
export function xaRecRefineOne(ftype: unknown, to: unknown, rtab: unknown, tnames: unknown, tpset: unknown, ctx: unknown, ratab: unknown, depth: unknown): unknown {
  const rt = xaRecRefineTarget(ftype, ratab);
  if ((!(rt === null))) {
    const _d = xaRecChkDepth((depth + 1n));
    return xaRecRefineFields(xaRecPFields(xaRecParse(rt)), to, rtab, tnames, tpset, ctx, ratab, (depth + 1n), null);
  } else {
    const r = xaRefTypePred(ftype, to, rtab, tnames, tpset, ctx);
    if ((r === null)) {
      return null;
    } else {
      return tail(r);
    }
  }
}

/**
 * Binder contract of a record-typed parameter or return (`(base . pred)`), or nil when no field is refined;
 * the base type keeps its spelling with inline field refinements stripped (`xa-rec-strip-ref`), and alias
 * expansion reduces refined field aliases to their base later.
 */
export function xaRecRefinePred(rawt: unknown, to: unknown, rtab: unknown, tnames: unknown, tpset: unknown, ctx: unknown, ratab: unknown): unknown {
  const rt = xaRecRefineTarget(rawt, ratab);
  if ((rt === null)) {
    return null;
  } else {
    const p = xaRecRefineFields(xaRecPFields(xaRecParse(rt)), to, rtab, tnames, tpset, ctx, ratab, 1n, null);
    if ((p === null)) {
      return null;
    } else {
      return cons(xaRecStripRef(rawt, tnames, tpset), p);
    }
  }
}

/**
 * True when a record type (directly, under `(? ...)`, or nested in a field) has a field type that may be an
 * inline refinement spec (a list of 3+ items), so the refinement desugar's shallow scan runs on its unit.
 */
export function xaRecRefScanP(typ: unknown): unknown {
  return xaRecRefScanLoop([typ], 0n);
}

/** Worklist worker of `xa-rec-ref-scan-p`, bounded by a node budget. */
export function xaRecRefScanLoop(stk: unknown, n: unknown): unknown {
  if (((stk === null) || (n > 4096n))) {
    return null;
  } else {
    const x = head(stk);
    if (al_truthy(xaRecTypeP(x))) {
      return xaRecRefScanLoop(xaRecRefScanItems(tail(x), tail(stk)), (n + 1n));
    } else if ((pairp(x) &&
      al_truthy(xaProperListP(x)) &&
      al_equal(xaListLen(x), 2n) &&
      al_truthy(xaRecSymIsP(head(x), "?")))) {
      return xaRecRefScanLoop(cons(nth(1n, x), tail(stk)), (n + 1n));
    } else if ((pairp(x) && al_truthy(xaProperListP(x)) && (xaListLen(x) >= 3n) && (n > 0n))) {
      return true;
    } else {
      return xaRecRefScanLoop(tail(stk), (n + 1n));
    }
  }
}

/** Pushes the field type of every `(:k T)` / `(:k :opt T)` item of a record form onto `stk`. */
export function xaRecRefScanItems(items: unknown, stk: unknown): unknown {
  if ((pairp(items) === null)) {
    return stk;
  } else if ((pairp(head(items)) && al_truthy(xaProperListP(head(items))) && (xaListLen(head(items)) >= 2n))) {
    return xaRecRefScanItems(tail(items), cons(head(reverse(head(items))), stk));
  } else {
    return xaRecRefScanItems(tail(items), stk);
  }
}

