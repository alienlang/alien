// [Alien pure view (ts) | 187 fns, 0 structs | 0 effectful]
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

/** Erlang reserved keywords (OTP 27+, including maybe/else) */
export function xarErlKw(): ReadonlyMap<unknown, unknown> {
  return xarListToSet(
    [
      "after",
      "and",
      "andalso",
      "band",
      "begin",
      "bnot",
      "bor",
      "bsl",
      "bsr",
      "bxor",
      "case",
      "catch",
      "cond",
      "div",
      "end",
      "fun",
      "if",
      "let",
      "not",
      "of",
      "or",
      "orelse",
      "receive",
      "rem",
      "try",
      "when",
      "xor",
      "maybe",
      "else"
    ]
  );
}

/** Auto-imported Erlang BIFs that user-defined top-level functions must not shadow */
export function xarErlBifs(): unknown {
  return xarListToSet(
    [
      "abs",
      "apply",
      "atom_to_binary",
      "atom_to_list",
      "binary_part",
      "binary_to_atom",
      "binary_to_existing_atom",
      "binary_to_float",
      "binary_to_integer",
      "binary_to_list",
      "binary_to_term",
      "bit_size",
      "bitstring_to_list",
      "byte_size",
      "ceil",
      "date",
      "demonitor",
      "element",
      "erase",
      "error",
      "exit",
      "float",
      "float_to_binary",
      "float_to_list",
      "floor",
      "garbage_collect",
      "get",
      "get_keys",
      "group_leader",
      "halt",
      "hd",
      "integer_to_binary",
      "integer_to_list",
      "iolist_size",
      "iolist_to_binary",
      "is_alive",
      "is_atom",
      "is_binary",
      "is_bitstring",
      "is_boolean",
      "is_float",
      "is_function",
      "is_integer",
      "is_list",
      "is_map",
      "is_map_key",
      "is_number",
      "is_pid",
      "is_port",
      "is_process_alive",
      "is_record",
      "is_reference",
      "is_tuple",
      "length",
      "link",
      "list_to_atom",
      "list_to_binary",
      "list_to_bitstring",
      "list_to_existing_atom",
      "list_to_float",
      "list_to_integer",
      "list_to_pid",
      "list_to_port",
      "list_to_ref",
      "list_to_tuple",
      "make_ref",
      "map_get",
      "map_size",
      "max",
      "min",
      "monitor",
      "monitor_node",
      "node",
      "nodes",
      "now",
      "open_port",
      "pid_to_list",
      "port_close",
      "port_command",
      "port_connect",
      "port_control",
      "pre_loaded",
      "process_flag",
      "process_info",
      "processes",
      "purge_module",
      "put",
      "register",
      "registered",
      "round",
      "self",
      "setelement",
      "size",
      "spawn",
      "spawn_link",
      "spawn_monitor",
      "spawn_opt",
      "split_binary",
      "statistics",
      "term_to_binary",
      "throw",
      "time",
      "tl",
      "trunc",
      "tuple_size",
      "tuple_to_list",
      "unlink",
      "unregister",
      "whereis"
    ]
  );
}

/** Reserved helper names emitted by this renderer */
export function xarErlHelperNames(): unknown {
  return [
    "al_truthy",
    "al_assert",
    "al_div",
    "al_mod",
    "al_wrap",
    "al_equal",
    "al_eq",
    "al_vec",
    "al_at",
    "al_map_get_or",
    "al_vec_get_or",
    "al_list_head_or",
    "al_try_parse_lisp",
    "al_put",
    "al_len",
    "al_sub",
    "al_nth",
    "al_cons",
    "al_car",
    "al_cdr",
    "al_str",
    "al_int",
    "al_f64",
    "al_sym",
    "al_vec_sum",
    "al_apply",
    "al_future",
    "al_force",
    "al_try",
    "al_while",
    "al_pairp",
    "al_null",
    "al_vecp",
    "al_futurep",
    "al_toplevel"
  ];
}

/** Check whether an ASCII byte is a lowercase letter `a`..`z` for Erlang atom/variable classification. */
export function xarErlIsLower(cc: unknown): unknown {
  return (al_bool((cc >= 97n)) && al_bool((cc <= 122n)));
}

/** Check whether an ASCII byte is an uppercase letter `A`..`Z` for Erlang variable classification. */
export function xarErlIsUpper(cc: unknown): unknown {
  return (al_bool((cc >= 65n)) && al_bool((cc <= 90n)));
}

/** Check whether an ASCII byte is an ASCII digit `0`..`9`. */
export function xarErlIsDigit(cc: unknown): unknown {
  return (al_bool((cc >= 48n)) && al_bool((cc <= 57n)));
}

/** Lowercase an ASCII uppercase byte and return it as a 1-byte string for Erlang atom sanitization. */
export function xarErlLowCc(cc: unknown): unknown {
  if (al_truthy(xarErlIsUpper(cc))) {
    return bytesByte(al_wrap((cc + 32n)));
  } else {
    return bytesByte(cc);
  }
}

/** Format a byte as an Erlang `\x{NN}` escape for control characters or non-UTF-8 raw bytes. */
export function xarErlHexEsc(cc: unknown): unknown {
  return ("\\x{" + xarHexNibble(((cc >> 4n) & 15n)) + xarHexNibble((cc & 15n)) + "}");
}

/** Valid Erlang string / single-quoted atom escaper (handles UTF-8 and raw bytes) */
export function xarErlEscapeQuotedLoop(s: unknown, i: unknown, n: unknown, qcc: unknown, seg: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    const acc2 = xarCgeFlush(s, seg, i, acc);
    const qstr = bytesByte(qcc);
    return bytesConcat(cons(qstr, reverse(cons(qstr, acc2))));
  } else {
    const cc = al_at(s, i);
    if (((cc === qcc) || (cc === 92n) || (cc < 32n) || (cc === 127n))) {
      const acc2 = xarCgeFlush(s, seg, i, acc);
      const rep = ((cc === 10n) ? "\\n" : ((cc === 13n) ? "\\r" : ((cc === 9n) ? "\\t" : ((cc === 92n) ? "\\\\" : ((cc === 34n) ? "\\\"" : ((cc === 39n) ? "\\'" : xarErlHexEsc(cc)))))));
      return xarErlEscapeQuotedLoop(s, al_wrap((i + 1n)), n, qcc, al_wrap((i + 1n)), cons(rep, acc2));
    } else if ((cc >= 128n)) {
      const k = xarUtf8SeqLen(s, i, n);
      if ((k > 0n)) {
        return xarErlEscapeQuotedLoop(s, al_wrap((i + k)), n, qcc, seg, acc);
      } else {
        return xarErlEscapeQuotedLoop(s, al_wrap((i + 1n)), n, qcc, al_wrap((i + 1n)), cons(xarErlHexEsc(cc), xarCgeFlush(s, seg, i, acc)));
      }
    } else {
      return xarErlEscapeQuotedLoop(s, al_wrap((i + 1n)), n, qcc, seg, acc);
    }
  }
}

/** Wrap a byte string as a double-quoted Erlang string literal with lossless UTF-8 and raw-byte escaping. */
export function xarErlEscapeStr(s: unknown): unknown {
  return xarErlEscapeQuotedLoop(s, 0n, al_len(s), 34n, 0n, null);
}

/** Wrap a raw symbol string as a single-quoted Erlang atom literal with lossless escaping. */
export function xarErlEscapeAtomQ(s: unknown): unknown {
  return xarErlEscapeQuotedLoop(s, 0n, al_len(s), 39n, 0n, null);
}

/** Check if raw string is a valid bare unquoted Erlang atom */
export function xarErlBareAtomCharsP(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const cc = al_at(s, i);
    if ((al_truthy(xarErlIsLower(cc)) || al_truthy(xarErlIsDigit(cc)) || (cc === 95n))) {
      return xarErlBareAtomCharsP(s, al_wrap((i + 1n)), n);
    } else {
      return null;
    }
  }
}

/** Check whether a raw string is a valid unquoted Erlang atom that does not collide with Erlang keywords. */
export function xarErlBareAtomP(s: unknown, kw: unknown): unknown {
  const n = al_len(s);
  return (
    (n > 0n)
      ? (
        al_truthy(xarErlIsLower(al_at(s, 0n)))
          ? (al_truthy(xarErlBareAtomCharsP(s, 1n, n)) ? al_bool((!kw.has(s))) : null)
          : null
      )
      : null
  );
}

/** Compute a deterministic 32-bit FNV-1a hash of byte string `s` using 61-bit fixnum arithmetic. */
export function xarFnv1aLoop(s: unknown, i: unknown, n: unknown, h: unknown): unknown {
  if ((i >= n)) {
    return h;
  } else {
    return xarFnv1aLoop(s, al_wrap((i + 1n)), n, (al_wrap(((h ^ al_at(s, i)) * 16777619n)) & 4294967295n));
  }
}

/** Format a 32-bit FNV-1a hash as 8 lowercase hexadecimal digits for deterministic long-atom suffixes. */
export function xarHashHex8(s: unknown): unknown {
  const h = xarFnv1aLoop(s, 0n, al_len(s), 2166136261n);
  return (xarHexNibble(((h >> 28n) & 15n)) + xarHexNibble(((h >> 24n) & 15n)) + xarHexNibble(((h >> 20n) & 15n)) + xarHexNibble(((h >> 16n) & 15n)) + xarHexNibble(((h >> 12n) & 15n)) + xarHexNibble(((h >> 8n) & 15n)) + xarHexNibble(((h >> 4n) & 15n)) + xarHexNibble((h & 15n)));
}

/**
 * Step back from `lim` past UTF-8 continuation bytes so slicing `s` at the returned offset never splits
 * a valid multi-byte UTF-8 sequence.
 */
export function xarUtf8SafeCut(s: unknown, lim: unknown): unknown {
  if ((lim <= 0n)) {
    return 0n;
  } else {
    const b = al_at(s, lim);
    if (((b >= 128n) && (b <= 191n))) {
      return xarUtf8SafeCut(s, al_wrap((lim - 1n)));
    } else {
      return lim;
    }
  }
}

/**
 * Measure the BEAM UTF-8 byte length of an escaped Erlang atom (valid UTF-8 sequences keep their
 * byte length; ill-formed bytes `>= 128` escape to `\x{XX}` which occupies 2 UTF-8 bytes in BEAM).
 */
export function xarErlAtomUtf8Len(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const cc = al_at(s, i);
    if ((cc < 128n)) {
      return xarErlAtomUtf8Len(s, al_wrap((i + 1n)), n, al_wrap((acc + 1n)));
    } else {
      const k = xarUtf8SeqLen(s, i, n);
      if ((k > 0n)) {
        return xarErlAtomUtf8Len(s, al_wrap((i + k)), n, al_wrap((acc + k)));
      } else {
        return xarErlAtomUtf8Len(s, al_wrap((i + 1n)), n, al_wrap((acc + 2n)));
      }
    }
  }
}

/**
 * Find the largest raw byte prefix offset of `s` whose BEAM UTF-8 atom length does not exceed `lim`,
 * never splitting a valid multi-byte UTF-8 sequence.
 */
export function xarErlAtomUtf8Cut(s: unknown, i: unknown, n: unknown, lim: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return i;
  } else {
    const cc = al_at(s, i);
    if ((cc < 128n)) {
      if ((al_wrap((acc + 1n)) > lim)) {
        return i;
      } else {
        return xarErlAtomUtf8Cut(s, al_wrap((i + 1n)), n, lim, al_wrap((acc + 1n)));
      }
    } else {
      const k = xarUtf8SeqLen(s, i, n);
      if ((k > 0n)) {
        if ((al_wrap((acc + k)) > lim)) {
          return i;
        } else {
          return xarErlAtomUtf8Cut(s, al_wrap((i + k)), n, lim, al_wrap((acc + k)));
        }
      } else if ((al_wrap((acc + 2n)) > lim)) {
        return i;
      } else {
        return xarErlAtomUtf8Cut(s, al_wrap((i + 1n)), n, lim, al_wrap((acc + 2n)));
      }
    }
  }
}

/**
 * Cap an Erlang atom or identifier string to `max-len` BEAM UTF-8 bytes (below BEAM's 255-byte hard
 * limit) by keeping a sequence-safe prefix plus a deterministic `_h<8hex>` suffix.
 */
export function xarErlCapAtom(s: unknown, maxLen: unknown): unknown {
  const n = al_len(s);
  if ((xarErlAtomUtf8Len(s, 0n, n, 0n) <= maxLen)) {
    return s;
  } else {
    const cut = xarErlAtomUtf8Cut(s, 0n, n, al_wrap((maxLen - 10n)), 0n);
    return (al_sub(s, 0n, cut) + "_h" + xarHashHex8(s));
  }
}

/**
 * Render an Alien symbol as a bare Erlang atom when valid, or a single-quoted Erlang atom otherwise,
 * capping BEAM UTF-8 atom length safely below BEAM's 255-byte limit.
 */
export function xarErlAtomLit(raw: unknown, kw: unknown): unknown {
  const r = xarErlCapAtom(raw, 240n);
  if (al_truthy(xarErlBareAtomP(r, kw))) {
    return r;
  } else {
    return xarErlEscapeAtomQ(r);
  }
}

/** Sanitize raw Alien identifier to lowercase unquoted Erlang atom base */
export function xarErlSanAtomLoop(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const cc = al_at(s, i);
    if (((cc === 45n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 62n))) {
      return xarErlSanAtomLoop(s, al_wrap((i + 2n)), n, cons("_to_", acc));
    } else if ((cc === 45n)) {
      return xarErlSanAtomLoop(s, al_wrap((i + 1n)), n, cons("_", acc));
    } else if ((al_truthy(xarErlIsLower(cc)) || al_truthy(xarErlIsDigit(cc)) || (cc === 95n))) {
      return xarErlSanAtomLoop(s, al_wrap((i + 1n)), n, cons(bytesByte(cc), acc));
    } else if (al_truthy(xarErlIsUpper(cc))) {
      return xarErlSanAtomLoop(s, al_wrap((i + 1n)), n, cons(xarErlLowCc(cc), acc));
    } else {
      const tok = xarSanSpecial(cc, null, al_bool((!(acc === null))));
      return xarErlSanAtomLoop(s, al_wrap((i + 1n)), n, cons(tok, acc));
    }
  }
}

/**
 * Ensure a sanitized Erlang atom starts with a lowercase letter (prefixing `a_`), stays safely below
 * BEAM's 255-char atom cap, and avoids Erlang keywords by appending `_`.
 */
export function xarErlFixAtomHead(s: unknown, kw: unknown): unknown {
  const s1 = ((al_len(s) === 0n) ? "a_sym" : s);
  const c0 = al_at(s1, 0n);
  const s2 = (al_truthy(xarErlIsLower(c0)) ? s1 : ("a_" + s1));
  const s3 = xarErlCapAtom(s2, 220n);
  if (kw.has(s3)) {
    return (s3 + "_");
  } else {
    return s3;
  }
}

/** Compute the base lowercase unquoted Erlang atom name for an Alien identifier, mapping `_` to `a_wild`. */
export function xarErlSanAtomBase(raw: unknown, kw: unknown): unknown {
  if (al_equal(raw, "_")) {
    return "a_wild";
  } else {
    return xarErlFixAtomHead(xarErlSanAtomLoop(raw, 0n, al_len(raw), null), kw);
  }
}

/** Sanitize and `_`-join dot-separated module path segments into a single lowercase Erlang atom. */
export function xarErlModSegsLoop(segs: unknown, kw: unknown, acc: unknown): unknown {
  if ((segs === null)) {
    return xarErlFixAtomHead(stringJoin(reverse(acc), "_"), kw);
  } else {
    return xarErlModSegsLoop(tail(segs), kw, cons(xarErlSanAtomBase(head(segs), kw), acc));
  }
}

/** Convert a dotted Alien module name into a valid unquoted Erlang module atom. */
export function xarErlModAtom(mraw: unknown, kw: unknown): unknown {
  const segs = xarSplitDotLoop(mraw, 0n, al_len(mraw), 0n, null);
  return xarErlModSegsLoop(segs, kw, null);
}

/** Precompute base Erlang atom identifiers and a raw-to-base map in one pass so collision assignment avoids re-sanitizing symbols. */
export function xarErlMangleBasesAndMap(names: unknown, kw: unknown, bases: unknown, bmap: unknown): unknown {
  if ((names === null)) {
    return [bases, bmap];
  } else {
    const raw = head(names);
    const b = xarErlSanAtomBase(raw, kw);
    return xarErlMangleBasesAndMap(tail(names), kw, mapPut(bases, b, true), mapPut(bmap, raw, b));
  }
}

/** Assign unique Erlang atom identifiers across all symbols while populating the `scache` memo table. */
export function xarErlMangleAssign2(names: unknown, kw: unknown, bases: unknown, bmap: unknown, taken: unknown, ov: unknown, scache: unknown, udefs: unknown): unknown {
  if ((names === null)) {
    return [taken, ov, scache];
  } else {
    const raw = head(names);
    const b = bmap.get(raw);
    const hit = taken.get(b);
    const bifOk = (al_equal(hit, sym("bif")) && al_bool((udefs.get(raw) === null)));
    if ((al_equal(raw, "_") || (hit === null) || al_truthy(bifOk))) {
      return xarErlMangleAssign2(tail(names), kw, bases, bmap, mapPut(taken, b, raw), ov, mapPut(scache, raw, b), udefs);
    } else {
      const cand = xarMangleFresh(b, 2n, taken, bases);
      return xarErlMangleAssign2(tail(names), kw, bases, bmap, mapPut(taken, cand, raw), mapPut(ov, ("mg: " + raw), cand), mapPut(scache, raw, cand), udefs);
    }
  }
}

/** Seed the Erlang mangling table with auto-imported BIF names marked `'bif` so only user-defined functions of the same name get suffixed. */
export function xarErlMarkBifs(ks: unknown, taken: unknown): unknown {
  if ((ks === null)) {
    return taken;
  } else {
    return xarErlMarkBifs(tail(ks), mapPut(taken, head(ks), sym("bif")));
  }
}

/** Collect user-defined function, macro, and `defvar` names across top-level and module forms to protect Erlang BIFs and helpers. */
export function xarErlCollectAllUdefs(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const f = head(stk);
    const rest = tail(stk);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarErlCollectAllUdefs(rest, acc);
    } else if (((al_eq(head(f), sym("def")) ||
        al_eq(head(f), sym("defun")) ||
        al_eq(head(f), sym("def-")) ||
        al_eq(head(f), sym("defun-local"))) &&
      pairp(tail(f)) &&
      al_truthy(xarFnHdrP(head(tail(f)))))) {
      const [_fsym, fraw, _tps] = xarSplitFnHdr(head(tail(f)));
      return xarErlCollectAllUdefs(rest, mapPut(acc, fraw, true));
    } else if (((al_eq(head(f), sym("defmacro")) || al_eq(head(f), sym("defvar"))) &&
      pairp(tail(f)) &&
      symbolp(head(tail(f))))) {
      return xarErlCollectAllUdefs(rest, mapPut(acc, al_str(head(tail(f))), true));
    } else if ((al_eq(head(f), sym("module")) && pairp(tail(f)))) {
      return xarErlCollectAllUdefs(xarAppendFast(tail(tail(f)), rest), acc);
    } else {
      return xarErlCollectAllUdefs(rest, acc);
    }
  }
}

/** Build the per-program Erlang keyword, `scache`, and injective atom mangling map preventing symbol, BIF, and `al_*` helper collisions. */
export function xarErlBuildMangle(forms: unknown, stbl: unknown): unknown {
  const kw00 = mapPut(xarErlKw(), "qm-on", true);
  const kw0 = xarTopSlashMarks(stbl, xarMergeMap(kw00, xarQualModsLoop(forms, new Map())));
  const names = xarCollectSyms(forms, null, new Map(), null);
  const udefs = xarErlCollectAllUdefs(forms, new Map());
  const bifs = xarErlBifs();
  const taken0 = xarErlMarkBifs(mapKeys(bifs), xarListToSet(xarErlHelperNames()));
  const [bases, bmap] = xarErlMangleBasesAndMap(names, kw0, new Map(), new Map());
  const [taken, ov, scache] = xarErlMangleAssign2(names, kw0, bases, bmap, taken0, new Map(), new Map(), udefs);
  return mapPut(xarMangleMarks(mapKeys(taken), xarMergeMap(kw0, ov)), sym("scache"), scache);
}

/** Look up the injective mangled Erlang atom via `scache` fast path, `mg:` override, or base atom sanitization. */
export function xarErlAtomIdent(raw: unknown, kw: unknown): unknown {
  const sc = kw.get(sym("scache"));
  const shit = ((sc === null) ? null : sc.get(raw));
  if ((!(shit === null))) {
    return shit;
  } else {
    const hit = kw.get(("mg: " + raw));
    if ((!(hit === null))) {
      return hit;
    } else {
      return xarErlSanAtomBase(raw, kw);
    }
  }
}

/** Sanitize Alien variable name to valid Erlang variable ([A-Z_][A-Za-z0-9_]*) */
export function xarErlVarLoop(s: unknown, i: unknown, n: unknown, capNext: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const cc = al_at(s, i);
    if (((cc === 45n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 62n))) {
      return xarErlVarLoop(s, al_wrap((i + 2n)), n, true, cons("To", acc));
    } else if (((cc === 45n) || (cc === 95n))) {
      return xarErlVarLoop(s, al_wrap((i + 1n)), n, true, acc);
    } else if ((al_truthy(xarErlIsLower(cc)) || al_truthy(xarErlIsUpper(cc)) || al_truthy(xarErlIsDigit(cc)))) {
      const ch = ((al_truthy(capNext) && al_truthy(xarErlIsLower(cc))) ? xarCapCc(cc) : bytesByte(cc));
      return xarErlVarLoop(s, al_wrap((i + 1n)), n, null, cons(ch, acc));
    } else {
      const tok = xarSanSpecial(cc, true, al_bool((!(acc === null))));
      return xarErlVarLoop(s, al_wrap((i + 1n)), n, true, cons(tok, acc));
    }
  }
}

/**
 * Convert an Alien variable name into a valid Erlang variable base matching `[A-Z_][A-Za-z0-9_]*`,
 * capping length safely below BEAM's 255-char limit.
 */
export function xarErlVarBase(raw: unknown): unknown {
  const res = (al_equal(raw, "_") ? "_" : ((al_len(raw) === 0n) ? "V" : ((al_at(raw, 0n) === 95n) ? (() => {
    const rest = xarErlVarLoop(raw, 1n, al_len(raw), true, null);
    if ((al_len(rest) === 0n)) {
      return "_V";
    } else {
      return ("_" + rest);
    }
  })() : (() => {
    const b = xarErlVarLoop(raw, 0n, al_len(raw), true, null);
    if ((al_len(b) === 0n)) {
      return "V";
    } else if (al_truthy(xarErlIsUpper(al_at(b, 0n)))) {
      return b;
    } else if (al_truthy(xarErlIsLower(al_at(b, 0n)))) {
      return (xarCapCc(al_at(b, 0n)) + al_sub(b, 1n, al_len(b)));
    } else {
      return ("V" + b);
    }
  })())));
  if ((al_len(res) > 220n)) {
    return xarErlCapAtom(res, 220n);
  } else {
    return res;
  }
}

/** Erlang env: (vec rmap used kw curmod aliases unqual funs vars) */
export function xarErlEnvMake(rmap: unknown, used: unknown, kw: unknown, curmod: unknown, aliases: unknown, unqual: unknown, funs: unknown, vars: unknown): unknown {
  return [rmap, used, kw, curmod, aliases, unqual, funs, vars];
}

/** Read the local variable rename map slot from an Erlang renderer environment vector. */
export function xarErlEnvRmap(e: unknown): unknown {
  return al_at(e, 0n);
}

/** Read the set of already-allocated Erlang variable names from an Erlang environment vector. */
export function xarErlEnvUsed(e: unknown): unknown {
  return al_at(e, 1n);
}

/** Read the keyword and injective mangling map slot from an Erlang environment vector. */
export function xarErlEnvKw(e: unknown): unknown {
  return al_at(e, 2n);
}

/** Read the enclosing lowercase module name (or nil at top level) from an Erlang environment vector. */
export function xarErlEnvCurmod(e: unknown): unknown {
  return al_at(e, 3n);
}

/** Read the imported module alias map slot from an Erlang environment vector. */
export function xarErlEnvAliases(e: unknown): unknown {
  return al_at(e, 4n);
}

/** Read the unqualified-import lookup map slot from an Erlang environment vector. */
export function xarErlEnvUnqual(e: unknown): unknown {
  return al_at(e, 5n);
}

/** Read the prescanned function name/arity table slot from an Erlang environment vector. */
export function xarErlEnvFuns(e: unknown): unknown {
  return al_at(e, 6n);
}

/** Read the prescanned zero-arity `defvar` thunk table slot from an Erlang environment vector. */
export function xarErlEnvVars(e: unknown): unknown {
  return al_at(e, 7n);
}

/** Return a copy of an Erlang environment with an updated set of allocated variable names, reusing `e` when unchanged. */
export function xarErlEnvWithUsed(e: unknown, used: unknown): unknown {
  if (al_eq(xarErlEnvUsed(e), used)) {
    return e;
  } else {
    return xarErlEnvMake(xarErlEnvRmap(e), used, xarErlEnvKw(e), xarErlEnvCurmod(e), xarErlEnvAliases(e), xarErlEnvUnqual(e), xarErlEnvFuns(e), xarErlEnvVars(e));
  }
}

/** Return a copy of an Erlang environment with updated current module, import aliases, and unqualified imports. */
export function xarErlEnvWithMod(e: unknown, curmod: unknown, aliases: unknown, unqual: unknown): unknown {
  return xarErlEnvMake(xarErlEnvRmap(e), xarErlEnvUsed(e), xarErlEnvKw(e), curmod, aliases, unqual, xarErlEnvFuns(e), xarErlEnvVars(e));
}

/** Probe `Base_1`, `Base_2`, ... until finding an unused Erlang variable name to preserve single-assignment semantics. */
export function xarErlFreshVarLoop(base: unknown, k: unknown, used: unknown): unknown {
  const cand = (base + "_" + al_str(k));
  if (used.has(cand)) {
    return xarErlFreshVarLoop(base, al_wrap((k + 1n)), used);
  } else {
    return cand;
  }
}

/** Allocate a fresh single-assignment Erlang variable for a binding (keeping `_` blank) and record it in the scope. */
export function xarErlAllocVar(rawSym: unknown, env: unknown): unknown {
  const raw = (symbolp(rawSym) ? al_str(rawSym) : "_v");
  if (al_equal(raw, "_")) {
    return ["_", env];
  } else {
    const base = xarErlVarBase(raw);
    const used = xarErlEnvUsed(env);
    const chosen = (used.has(base) ? xarErlFreshVarLoop(base, 1n, used) : base);
    const nrmap = mapPut(xarErlEnvRmap(env), raw, chosen);
    const nused = mapPut(used, chosen, true);
    return [chosen, xarErlEnvMake(nrmap, nused, xarErlEnvKw(env), xarErlEnvCurmod(env), xarErlEnvAliases(env), xarErlEnvUnqual(env), xarErlEnvFuns(env), xarErlEnvVars(env))];
  }
}

/** Allocate a fresh synthetic Erlang temporary variable (e.g. `AlCond_1`, `Result_1`) and mark it used. */
export function xarErlFreshTmp(pfx: unknown, env: unknown): unknown {
  const used = xarErlEnvUsed(env);
  const chosen = xarErlFreshVarLoop(pfx, 1n, used);
  return [chosen, xarErlEnvWithUsed(env, mapPut(used, chosen, true))];
}

/** Float literal normalizer (Erlang requires digits on both sides of '.', no NaN/Inf literals) */
export function xarErlFindCharLoop(s: unknown, i: unknown, n: unknown, cc: unknown): unknown {
  if ((i >= n)) {
    return -1n;
  } else if ((al_at(s, i) === cc)) {
    return i;
  } else {
    return xarErlFindCharLoop(s, al_wrap((i + 1n)), n, cc);
  }
}

/** Normalize numeric string syntax to satisfy Erlang's strict float grammar requiring digits on both sides of `.`. */
export function xarErlFixFloatStr(s: unknown): unknown {
  const n = al_len(s);
  const dot = xarErlFindCharLoop(s, 0n, n, 46n);
  const el = xarErlFindCharLoop(s, 0n, n, 101n);
  const eu = xarErlFindCharLoop(s, 0n, n, 69n);
  const epos = ((el >= 0n) ? el : eu);
  if (((dot < 0n) && (epos >= 0n))) {
    return (al_sub(s, 0n, epos) + ".0" + al_sub(s, epos, n));
  } else if ((dot < 0n)) {
    return (s + ".0");
  } else if ((dot === 0n)) {
    return ("0" + s);
  } else if (((dot === 1n) && (al_at(s, 0n) === 45n))) {
    return ("-0" + al_sub(s, 1n, n));
  } else if ((al_wrap((dot + 1n)) === n)) {
    return (s + "0");
  } else if (((epos >= 0n) && (al_wrap((dot + 1n)) === epos))) {
    return (al_sub(s, 0n, al_wrap((dot + 1n))) + "0" + al_sub(s, epos, n));
  } else {
    return s;
  }
}

/** Render an f64 literal for Erlang, mapping NaN and +/-Inf to atoms (`al_nan`, `al_inf`, `al_neg_inf`) since BEAM rejects non-finite floats. */
export function xarErlF64Lit(x: unknown): unknown {
  const t0 = al_str(x);
  if ((!(x === x))) {
    return "al_nan";
  } else if (al_equal(t0, "inf")) {
    return "al_inf";
  } else if (al_equal(t0, "-inf")) {
    return "al_neg_inf";
  } else {
    return xarErlFixFloatStr(t0);
  }
}

/** Dispatch numeric literals to Erlang's float normalizer or exact arbitrary-precision integer printing. */
export function xarErlNumLit(x: unknown): unknown {
  if (f64p(x)) {
    return xarErlF64Lit(x);
  } else {
    return al_str(x);
  }
}

/** Render a compacted single-line `% Alien: (...)` source annotation comment for `--annotate` mode. */
export function xarErlAnnotateLine(form: unknown): unknown {
  if (al_truthy(xarT11SynthDefP(form))) {
    return "";
  } else {
    const raw = formatSexp(xarT11SrcView(form));
    const cmp = xarCompactStrLoop(raw, 0n, al_len(raw), 0n, null, null);
    return ("% Alien: " + cmp + "\n");
  }
}

/** Verify whether a file contains exactly one top-level `(module ...)` form and no sibling top-level forms. */
export function xarErlDetectSingleModLoop(forms: unknown, found: unknown): unknown {
  if ((forms === null)) {
    return found;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_eq(head(f), sym("module")) &&
      pairp(tail(f)) &&
      symbolp(head(tail(f))) &&
      (found === null))) {
      return xarErlDetectSingleModLoop(tail(forms), stringDowncase(al_str(head(tail(f)))));
    } else {
      return null;
    }
  }
}

/** Return the lowercased name of the sole top-level `(module ...)` form, or nil if the file has multiple/other top-level forms. */
export function xarErlSingleMod(forms: unknown): unknown {
  return xarErlDetectSingleModLoop(forms, null);
}

/** Check whether a module name is the file's sole top-level module so its definitions omit redundant `mod__` prefixes. */
export function xarErlIsSingleModP(mlow: unknown, stbl: unknown): unknown {
  return (
    al_bool((!(mlow === null))) &&
    (al_bool((!(stbl === null))) && al_equal(stbl.get("__erl_single_mod"), mlow))
  );
}

/** Compute a function or record's Erlang atom name, prefixing `mod__` when multiple modules share one Erlang module. */
export function xarErlFlatFnName(raw: unknown, curmod: unknown, kw: unknown, stbl: unknown): unknown {
  const base = xarErlAtomIdent(raw, kw);
  if (((curmod === null) || al_truthy(xarErlIsSingleModP(curmod, stbl)))) {
    return base;
  } else {
    return xarErlFixAtomHead((xarErlModAtom(curmod, kw) + "__" + base), kw);
  }
}

/**
 * Compute a function's Erlang arity from its parameter list, skipping the `&rest` marker itself so a
 * variadic tail counts as the single list argument callers pack it into.
 */
export function xarErlCountParamsLoop(ps: unknown, isMacro: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return acc;
  } else if (pairp(ps)) {
    if ((symbolp(head(ps)) && al_equal(stringDowncase(al_str(head(ps))), "&rest"))) {
      return xarErlCountParamsLoop(tail(ps), isMacro, acc);
    } else {
      return xarErlCountParamsLoop(tail(ps), isMacro, al_wrap((acc + 1n)));
    }
  } else if (symbolp(ps)) {
    return al_wrap((acc + 1n));
  } else {
    return acc;
  }
}

/**
 * Return the number of fixed leading parameters of a variadic function or `defmacro`, or -1 when the
 * parameter list is fixed-arity. A dotted tail `(a . xs)` counts as variadic only for `defmacro`, so
 * ordinary dotted-tail functions keep the same shape Python, JS, TS, Rust, and Go give them.
 */
export function xarFnFixedArity(ps: unknown, allowDot: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return -1n;
  } else if (pairp(ps)) {
    if ((symbolp(head(ps)) && al_equal(stringDowncase(al_str(head(ps))), "&rest"))) {
      if (pairp(tail(ps))) {
        return acc;
      } else {
        return -1n;
      }
    } else {
      return xarFnFixedArity(tail(ps), allowDot, al_wrap((acc + 1n)));
    }
  } else if (symbolp(ps)) {
    if (al_truthy(allowDot)) {
      return acc;
    } else {
      return -1n;
    }
  } else {
    return -1n;
  }
}

/**
 * Bind function or lambda parameters to fresh Erlang variables while collecting `-spec` types,
 * refinement predicates, and `!unique` notes (skipping the `&rest` marker itself).
 */
export function xarErlBindParamsEx(ps: unknown, isMacro: unknown, env: unknown, stbl: unknown, accN: unknown, accT: unknown, accP: unknown, accU: unknown): unknown {
  if ((ps === null)) {
    return [reverse(accN), reverse(accT), reverse(accP), reverse(accU), env];
  } else if (pairp(ps)) {
    if ((symbolp(head(ps)) && al_equal(stringDowncase(al_str(head(ps))), "&rest"))) {
      return xarErlBindParamsEx(tail(ps), isMacro, env, stbl, accN, accT, accP, accU);
    } else {
      const [sym_2, hasTy, ty, hasPred, pred] = xarSplitTypedParam(head(ps));
      const [nm, env2] = xarErlAllocVar(sym_2, env);
      const tys = (al_truthy(hasTy) ? xarErlRenderType(ty, env, stbl, null) : null);
      const naccP = (al_truthy(hasPred) ? cons(pred, accP) : accP);
      const naccU = (
        (al_truthy(hasTy) && al_truthy(xarTyIsUniqueP(ty)))
          ? cons((nm + ": " + al_str(ty)), accU)
          : accU
      );
      return xarErlBindParamsEx(tail(ps), isMacro, env2, stbl, cons(nm, accN), cons(tys, accT), naccP, naccU);
    }
  } else if (symbolp(ps)) {
    const [nm, env2] = xarErlAllocVar(ps, env);
    return [reverse(cons(nm, accN)), reverse(cons(null, accT)), reverse(accP), reverse(accU), env2];
  } else {
    return [reverse(accN), reverse(accT), reverse(accP), reverse(accU), env];
  }
}

/** Render a list of Alien type expressions into Erlang `-type`/`-spec` syntax strings. */
export function xarErlRenderTypeList(tys: unknown, env: unknown, stbl: unknown, tpset: unknown, acc: unknown): unknown {
  if ((tys === null)) {
    return reverse(acc);
  } else {
    return xarErlRenderTypeList(tail(tys), env, stbl, tpset, cons(xarErlRenderType(head(tys), env, stbl, tpset), acc));
  }
}

/**
 * Resolve a user type reference in Erlang across module-qualified, module-local, and imported scopes,
 * returning `(values rendered-name is-remote)`.
 */
export function xarErlResolveTypeAtom(raw: unknown, env: unknown, stbl: unknown): unknown {
  const kw = xarErlEnvKw(env);
  const low = stringDowncase(raw);
  const cm = xarErlEnvCurmod(env);
  if (((!(cm === null)) && al_truthy(xarModHasTypeP(cm, low, stbl)))) {
    return [xarErlFlatFnName(raw, cm, kw, stbl), null];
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
      const pfx = stringDowncase(al_sub(raw, 0n, sl));
      const mem = al_sub(raw, al_wrap((sl + 1n)), n);
      const al = xarErlEnvAliases(env);
      const tm = ((al === null) ? pfx : al_map_get_or(al, pfx, pfx));
      if (al_truthy(xarInlineModP(tm, stbl))) {
        return [xarErlFlatFnName(mem, tm, kw, stbl), null];
      } else {
        return [(xarErlModAtom(tm, kw) + ":" + xarErlAtomIdent(mem, kw)), true];
      }
    } else if (al_truthy((() => {
      const uq = xarErlEnvUnqual(env);
      const tm = ((uq === null) ? null : uq.get(low));
      return (
        (!(tm === null))
          ? (al_truthy(xarInlineModP(tm, stbl)) ? xarModHasTypeP(tm, low, stbl) : null)
          : null
      );
    })())) {
      return [xarErlFlatFnName(raw, xarErlEnvUnqual(env).get(low), kw, stbl), null];
    } else {
      return [xarErlAtomIdent(low, kw), null];
    }
  }
}

/** Convert a type parameter name to a valid Erlang type variable, mapping bare `_` to `_V` so `erlc` never rejects `-type t(_)`. */
export function xarErlTvarName(tp: unknown): unknown {
  const v = xarErlVarBase(tp);
  if (al_equal(v, "_")) {
    return "_V";
  } else {
    return v;
  }
}

/** Translate an Alien gradual type expression into idiomatic Erlang Dialyzer type syntax (`integer()`, `list(...)`, `fun(...)`, etc.). */
export function xarErlRenderType(ty0: unknown, env: unknown, stbl: unknown, tpset: unknown): unknown {
  const ty = xarCanonOrNilTy(ty0);
  const effTp = xarEffTpset(tpset, stbl);
  if (symbolp(ty)) {
    const [isb, nm] = xarStripBang(stringDowncase(al_str(ty)));
    const rawSym = (al_truthy(isb) ? al_sub(al_str(ty), 1n, al_len(al_str(ty))) : al_str(ty));
    if (((!(effTp === null)) && effTp.has(nm))) {
      return xarErlTvarName(nm);
    } else if ((al_equal(nm, "i64") || al_equal(nm, "int") || al_equal(nm, "fixnum"))) {
      return "integer()";
    } else if (al_truthy(xarStrEq2(nm, "num", "number"))) {
      return "number()";
    } else if (al_truthy(xarStrEq2(nm, "f64", "float"))) {
      return "float()";
    } else if (al_truthy(xarStrEq2(nm, "bool", "boolean"))) {
      return "boolean()";
    } else if ((al_equal(nm, "str") || al_equal(nm, "string") || al_equal(nm, "slice"))) {
      return "string()";
    } else if (al_truthy(xarStrEq2(nm, "sym", "symbol"))) {
      return "atom()";
    } else if (al_equal(nm, "pid")) {
      return "pid()";
    } else if ((al_equal(nm, "any") || al_equal(nm, "val") || al_equal(nm, "t"))) {
      return "any()";
    } else if ((al_equal(nm, "f64-vec") || al_equal(nm, "f32-vec"))) {
      return "list(float())";
    } else if ((al_equal(nm, "i64-vec") || al_equal(nm, "i32-vec") || al_equal(nm, "u8-vec"))) {
      return "list(integer())";
    } else if ((al_equal(nm, "list") || al_equal(nm, "vec") || al_equal(nm, "vector") || al_equal(nm, "pvec"))) {
      return "list()";
    } else if (al_equal(nm, "map")) {
      return "map()";
    } else if (al_equal(nm, "pair")) {
      return "{any(), any()}";
    } else if (al_equal(nm, "tuple")) {
      return "tuple()";
    } else if (al_equal(nm, "future")) {
      return "any()";
    } else {
      const [tatom, _rem] = xarErlResolveTypeAtom(rawSym, env, stbl);
      return (tatom + "()");
    }
  } else if ((pairp(ty) && symbolp(head(ty)))) {
    const [isb, hn] = xarStripBang(stringDowncase(al_str(head(ty))));
    const args = xarStripEffTypeArgs(tail(ty), hn, stbl, xarEnvToModCtx(env));
    const rawHd = (al_truthy(isb) ? al_sub(al_str(head(ty)), 1n, al_len(al_str(head(ty)))) : al_str(head(ty)));
    if (al_equal(hn, "?")) {
      const el = (pairp(args) ? xarErlRenderType(head(args), env, stbl, effTp) : "any()");
      return (el + " | nil");
    } else if (al_equal(hn, "tuple")) {
      const ts = xarErlRenderTypeList(args, env, stbl, effTp, null);
      return ("{" + stringJoin(ts, ", ") + "}");
    } else if (al_equal(hn, "future")) {
      return "any()";
    } else if ((al_equal(hn, "list") || al_equal(hn, "vec") || al_equal(hn, "pvec"))) {
      const el = (pairp(args) ? xarErlRenderType(head(args), env, stbl, effTp) : "any()");
      return ("list(" + el + ")");
    } else if (al_truthy(xarPrimVecHeadP(hn))) {
      if ((xarPrimVecLen(args) < 0n)) {
        return xarErlRenderType(head(ty), env, stbl, effTp);
      } else {
        return ("list(" + xarErlPrimVecElem(hn) + ")");
      }
    } else if (al_equal(hn, "map")) {
      const kt = (pairp(args) ? xarErlRenderType(head(args), env, stbl, effTp) : "any()");
      const vt = (
        (pairp(args) && pairp(tail(args)))
          ? xarErlRenderType(head(tail(args)), env, stbl, effTp)
          : "any()"
      );
      return ("#{" + kt + " => " + vt + "}");
    } else if (al_equal(hn, "pair")) {
      const at = (pairp(args) ? xarErlRenderType(head(args), env, stbl, effTp) : "any()");
      const bt = (
        (pairp(args) && pairp(tail(args)))
          ? xarErlRenderType(head(tail(args)), env, stbl, effTp)
          : "any()"
      );
      return ("{" + at + ", " + bt + "}");
    } else if (al_equal(hn, "values")) {
      const ts = xarErlRenderTypeList(args, env, stbl, effTp, null);
      if ((ts === null)) {
        return "{}";
      } else if ((tail(ts) === null)) {
        return head(ts);
      } else {
        return ("{" + stringJoin(ts, ", ") + "}");
      }
    } else if (al_truthy(xarStrEq2(hn, "fn", "function"))) {
      const ps = (
        (pairp(args) && al_truthy(xarProperListP(head(args))))
          ? xarErlRenderTypeList(head(args), env, stbl, effTp, null)
          : null
      );
      const rt = (
        (pairp(args) && pairp(tail(args)))
          ? xarErlRenderType(head(tail(args)), env, stbl, effTp)
          : "any()"
      );
      return ("fun((" + stringJoin(ps, ", ") + ") -> " + rt + ")");
    } else if (al_equal(hn, "struct")) {
      if ((pairp(args) && (tail(args) === null))) {
        return xarErlRenderType(head(args), env, stbl, effTp);
      } else {
        return "any()";
      }
    } else if (al_equal(hn, "or")) {
      const ts = xarDedupStrs(xarErlRenderTypeList(xarFlattenOrArgs(args), env, stbl, effTp, null));
      if ((ts === null)) {
        return "any()";
      } else {
        return stringJoin(ts, " | ");
      }
    } else if (al_equal(hn, "pid")) {
      return "pid()";
    } else {
      const [tatom, _rem] = xarErlResolveTypeAtom(rawHd, env, stbl);
      const ts = xarErlRenderTypeList(args, env, stbl, effTp, null);
      return (tatom + "(" + stringJoin(ts, ", ") + ")");
    }
  } else {
    return "any()";
  }
}

/** Prescan all top-level and module declarations to build function arity tables, `defvar` thunk tables, and the deduplicated `-export([...])` list. */
export function xarErlCollectFunsLoop(forms: unknown, curmod: unknown, modCtx: unknown, kw: unknown, stbl: unknown, funs: unknown, vars: unknown, exps: unknown, expSeen: unknown): unknown {
  if ((forms === null)) {
    return [funs, vars, reverse(exps)];
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarErlCollectFunsLoop(rem, curmod, modCtx, kw, stbl, funs, vars, exps, expSeen);
    } else {
      const hn = al_str(head(f));
      const flen = xarProperListLen(f);
      if (al_equal(hn, "import")) {
        return xarErlCollectFunsLoop(rem, curmod, xarModCtxApplyImport(modCtx, f, stbl), kw, stbl, funs, vars, exps, expSeen);
      } else if ((al_equal(hn, "module") && (flen >= 2n) && symbolp(head(tail(f))))) {
        const mlow = stringDowncase(al_str(head(tail(f))));
        const [f1, v1, e1] = xarErlCollectFunsLoop(tail(tail(f)), mlow, xarModCtxEmpty(mlow), kw, stbl, funs, vars, null, expSeen);
        const exps2 = xarRevAppend(e1, exps);
        const seen2 = xarErlAddSeenList(e1, expSeen);
        return xarErlCollectFunsLoop(rem, curmod, modCtx, kw, stbl, f1, v1, exps2, seen2);
      } else if (al_truthy(xarImplFormP(f))) {
        const [traw, _ty] = xarImplHdr(f);
        const tkey = xarResolveTraitKeyCtx(traw, modCtx, stbl);
        const tmod = xarKeyMod(tkey);
        const [mems, fwds] = xarImplExpansionPartsIn(f, tkey, curmod, stbl);
        const [f1, v1, e1] = xarErlCollectFunsLoop(mems, curmod, modCtx, kw, stbl, funs, vars, null, expSeen);
        const exps1 = xarRevAppend(e1, exps);
        const seen1 = xarErlAddSeenList(e1, expSeen);
        if ((fwds === null)) {
          return xarErlCollectFunsLoop(rem, curmod, modCtx, kw, stbl, f1, v1, exps1, seen1);
        } else {
          const [f2, v2, e2] = xarErlCollectFunsLoop(fwds, tmod, xarModCtxEmpty(tmod), kw, stbl, f1, v1, null, seen1);
          return xarErlCollectFunsLoop(rem, curmod, modCtx, kw, stbl, f2, v2, xarRevAppend(e2, exps1), xarErlAddSeenList(e2, seen1));
        }
      } else if (((flen >= 3n) &&
        (((al_equal(hn, "def") ||
              al_equal(hn, "defun") ||
              al_equal(hn, "def-") ||
              al_equal(hn, "defun-local")) &&
            al_truthy(xarFnHdrP(head(tail(f))))) ||
          (al_equal(hn, "defmacro") && symbolp(head(tail(f))))))) {
        const [_fsym, raw, _tps] = xarSplitFnHdr(head(tail(f)));
        const low = stringDowncase(raw);
        const isMac = al_equal(hn, "defmacro");
        const plist = head(tail(tail(f)));
        const arity = xarErlCountParamsLoop(plist, isMac, 0n);
        const fixK = xarFnFixedArity(plist, isMac, 0n);
        const ename = xarErlFlatFnName(raw, curmod, kw, stbl);
        const key = ((curmod === null) ? low : (curmod + "/" + low));
        const eaKey = (ename + "/" + al_str(arity));
        const funs0 = mapPut(mapPut(funs, key, cons(ename, arity)), ("__def_" + eaKey), true);
        const funs1 = ((fixK >= 0n) ? mapPut(funs0, ("__var_macro_" + key), fixK) : funs0);
        const isPub = xarStrEq2(hn, "def", "defun");
        const addExp = (al_truthy(isPub) ? al_bool((!expSeen.has(eaKey))) : null);
        return xarErlCollectFunsLoop(rem, curmod, modCtx, kw, stbl, funs1, vars, (al_truthy(addExp) ? cons(eaKey, exps) : exps), (al_truthy(addExp) ? mapPut(expSeen, eaKey, true) : expSeen));
      } else if ((al_equal(hn, "defvar") && (flen >= 2n) && symbolp(head(tail(f))))) {
        const raw = al_str(head(tail(f)));
        const low = stringDowncase(raw);
        const ename = xarErlFlatFnName(raw, curmod, kw, stbl);
        const key = ((curmod === null) ? low : (curmod + "/" + low));
        const eaKey = (ename + "/0");
        const funs1 = mapPut(funs, ("__def_" + eaKey), true);
        const vars1 = mapPut(vars, key, ename);
        return xarErlCollectFunsLoop(rem, curmod, modCtx, kw, stbl, funs1, vars1, exps, expSeen);
      } else {
        return xarErlCollectFunsLoop(rem, curmod, modCtx, kw, stbl, funs, vars, exps, expSeen);
      }
    }
  }
}

/** Insert a list of exported `name/arity` keys into the export deduplication map. */
export function xarErlAddSeenList(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else {
    return xarErlAddSeenList(tail(xs), mapPut(m, head(xs), true));
  }
}

/** Resolve a symbol call target to an Erlang local function, flattened inline-module function, or remote `mod:fn` call. */
export function xarErlResolveCallTarget(raw: unknown, env: unknown, stbl: unknown): unknown {
  const kw = xarErlEnvKw(env);
  const n = al_len(raw);
  const sl = (
    (al_equal(raw, "/") || al_equal(raw, "fx/") || al_equal(raw, "f64/"))
      ? -1n
      : xarLastSlashLoop(raw, 0n, n, -1n)
  );
  if (((sl > 0n) &&
    (al_wrap((sl + 1n)) < n) &&
    al_truthy(xarQualPrefixOk(raw, al_sub(raw, 0n, sl), kw)))) {
    const pfx = stringDowncase(al_sub(raw, 0n, sl));
    const mem = al_sub(raw, al_wrap((sl + 1n)), n);
    const al = xarErlEnvAliases(env);
    const tm = ((al === null) ? pfx : al_map_get_or(al, pfx, pfx));
    if (al_truthy(xarInlineModP(tm, stbl))) {
      return xarErlFlatFnName(mem, tm, kw, stbl);
    } else {
      return (xarErlModAtom(tm, kw) + ":" + xarErlAtomIdent(mem, kw));
    }
  } else {
    const low = stringDowncase(raw);
    const cm = xarErlEnvCurmod(env);
    if (((!(cm === null)) &&
      (al_truthy(xarModHasDefP(cm, low, stbl)) || xarErlEnvFuns(env).has((cm + "/" + low))))) {
      return xarErlFlatFnName(raw, cm, kw, stbl);
    } else if (al_truthy((() => {
      const uq = xarErlEnvUnqual(env);
      return (
        (!(uq === null))
          ? ((!(uq.get(low) === null)) ? xarInlineModP(uq.get(low), stbl) : null)
          : null
      );
    })())) {
      return xarErlFlatFnName(raw, xarErlEnvUnqual(env).get(low), kw, stbl);
    } else {
      return xarErlAtomIdent(raw, kw);
    }
  }
}

/** Look up a function's prescanned `(erlang-name . arity)` pair so bare function-value references emit `fun name/arity`. */
export function xarErlLookupFunEntry(raw: unknown, env: unknown, stbl: unknown): unknown {
  const funs = xarErlEnvFuns(env);
  const kw = xarErlEnvKw(env);
  const n = al_len(raw);
  const sl = (
    (al_equal(raw, "/") || al_equal(raw, "fx/") || al_equal(raw, "f64/"))
      ? -1n
      : xarLastSlashLoop(raw, 0n, n, -1n)
  );
  if (((sl > 0n) &&
    (al_wrap((sl + 1n)) < n) &&
    al_truthy(xarQualPrefixOk(raw, al_sub(raw, 0n, sl), kw)))) {
    const pfx = stringDowncase(al_sub(raw, 0n, sl));
    const meml = stringDowncase(al_sub(raw, al_wrap((sl + 1n)), n));
    const al = xarErlEnvAliases(env);
    const tm = ((al === null) ? pfx : al_map_get_or(al, pfx, pfx));
    return funs.get((tm + "/" + meml));
  } else {
    const low = stringDowncase(raw);
    const cm = xarErlEnvCurmod(env);
    const hitCm = ((cm === null) ? null : funs.get((cm + "/" + low)));
    if ((!(hitCm === null))) {
      return hitCm;
    } else {
      const uq = xarErlEnvUnqual(env);
      const tm = ((uq === null) ? null : uq.get(low));
      const hitUq = ((tm === null) ? null : funs.get((tm + "/" + low)));
      if ((!(hitUq === null))) {
        return hitUq;
      } else {
        return funs.get(low);
      }
    }
  }
}

/**
 * Look up the fixed leading parameter count of a variadic function or `defmacro` (`&rest` or dotted
 * tail) in scope, returning nil for fixed-arity callees.
 */
export function xarErlLookupVarMacro(raw: unknown, env: unknown, stbl: unknown): unknown {
  const funs = xarErlEnvFuns(env);
  const kw = xarErlEnvKw(env);
  const n = al_len(raw);
  const sl = (
    (al_equal(raw, "/") || al_equal(raw, "fx/") || al_equal(raw, "f64/"))
      ? -1n
      : xarLastSlashLoop(raw, 0n, n, -1n)
  );
  if (((sl > 0n) &&
    (al_wrap((sl + 1n)) < n) &&
    al_truthy(xarQualPrefixOk(raw, al_sub(raw, 0n, sl), kw)))) {
    const pfx = stringDowncase(al_sub(raw, 0n, sl));
    const meml = stringDowncase(al_sub(raw, al_wrap((sl + 1n)), n));
    const al = xarErlEnvAliases(env);
    const tm = ((al === null) ? pfx : al_map_get_or(al, pfx, pfx));
    return funs.get(("__var_macro_" + tm + "/" + meml));
  } else {
    const low = stringDowncase(raw);
    const cm = xarErlEnvCurmod(env);
    const hitCm = ((cm === null) ? null : funs.get(("__var_macro_" + cm + "/" + low)));
    if ((!(hitCm === null))) {
      return hitCm;
    } else {
      const uq = xarErlEnvUnqual(env);
      const tm = ((uq === null) ? null : uq.get(low));
      const hitUq = ((tm === null) ? null : funs.get(("__var_macro_" + tm + "/" + low)));
      if ((!(hitUq === null))) {
        return hitUq;
      } else {
        return funs.get(("__var_macro_" + low));
      }
    }
  }
}

/**
 * Split rendered call arguments into `k` fixed leading arguments (padding with `nil` if short) plus
 * one Erlang list packing all remaining variadic arguments for a `&rest` macro call.
 */
export function xarErlPackVarArgs(avals: unknown, k: unknown, acc: unknown): unknown {
  if ((k <= 0n)) {
    return reverse(cons(("[" + stringJoin(avals, ", ") + "]"), acc));
  } else if ((avals === null)) {
    return xarErlPackVarArgs(null, al_wrap((k - 1n)), cons("nil", acc));
  } else {
    return xarErlPackVarArgs(tail(avals), al_wrap((k - 1n)), cons(head(avals), acc));
  }
}

/**
 * Pack an Erlang call's trailing arguments into one list after `k` fixed leading arguments, leaving
 * a fixed-arity callee and an under-applied call untouched.
 */
export function xarErlPackRestArgs(avals: unknown, k: unknown): unknown {
  if (((k < 0n) || (xarProperListLen(avals) < k))) {
    return avals;
  } else {
    return xarErlPackVarArgs(avals, k, null);
  }
}

/** Look up a `defvar` binding in scope so value references emit a zero-arity thunk call `var()`. */
export function xarErlLookupVarDef(raw: unknown, env: unknown): unknown {
  const vars = xarErlEnvVars(env);
  const low = stringDowncase(raw);
  const cm = xarErlEnvCurmod(env);
  const hitCm = ((cm === null) ? null : vars.get((cm + "/" + low)));
  if ((!(hitCm === null))) {
    return hitCm;
  } else {
    return vars.get(low);
  }
}

/** Resolve ADT variant tag atom (clean idiomatic lowercase atom: None -> none, WorkResult -> work_result) */
export function xarErlAdtTag(vmem: unknown, kw: unknown): unknown {
  return xarErlAtomIdent(vmem, kw);
}

/**
 * Resolve struct record name atom, keeping a top-level name whose own text contains a slash
 * (`|S/a|` -> `s_div_a`) intact instead of reading it as a `module/member` record.
 */
export function xarErlStructRecName(raw: unknown, env: unknown, stbl: unknown): unknown {
  const kw = xarErlEnvKw(env);
  const key = xarStblResolveKey(raw, env, stbl);
  if ((key === null)) {
    return xarErlAtomIdent(raw, kw);
  } else {
    const sl = xarLastSlashLoop(key, 0n, al_len(key), -1n);
    if (((sl > 0n) &&
      (al_wrap((sl + 1n)) < al_len(key)) &&
      al_truthy(xarModHasTypeP(al_sub(key, 0n, sl), al_sub(key, al_wrap((sl + 1n)), al_len(key)), stbl)))) {
      const tm = al_sub(key, 0n, sl);
      const mem = al_sub(key, al_wrap((sl + 1n)), al_len(key));
      return xarErlFlatFnName(mem, tm, kw, stbl);
    } else {
      return xarErlAtomIdent((al_equal(stringDowncase(raw), key) ? raw : key), kw);
    }
  }
}

/** Render a quoted list as an Erlang `[...]` list literal, using `[... | Tail]` syntax on improper/dotted tails. */
export function xarErlQuoteList(xs: unknown, kw: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return xarFmtDelim("[", "]", reverse(acc), "    ", null, 100n);
  } else if ((pairp(xs) && (!(symbolp(head(xs)) && al_eq(head(xs), sym("__xa_vec_lit")))))) {
    return xarErlQuoteList(tail(xs), kw, cons(xarErlRenderQuote(head(xs), kw), acc));
  } else {
    const tailS = xarErlRenderQuote(xs, kw);
    return ("[" + stringJoin(reverse(acc), ", ") + " | " + tailS + "]");
  }
}

/** Render quoted Alien data into Erlang literals (`nil`, `true`, atoms, strings, `{al_vec, [...]}` tuples, or lists). */
export function xarErlRenderQuote(q: unknown, kw: unknown): unknown {
  if ((q === null)) {
    return "nil";
  } else if (al_eq(q, true)) {
    return "true";
  } else if (numberp(q)) {
    return al_str(q);
  } else if (f64p(q)) {
    return xarErlF64Lit(q);
  } else if (stringp(q)) {
    return xarErlEscapeStr(q);
  } else if (symbolp(q)) {
    return xarErlAtomLit(al_str(q), kw);
  } else if (vecp(q)) {
    return ("{al_vec, " + xarErlQuoteList(xarVecToList(q), kw, null) + "}");
  } else if (pairp(q)) {
    if ((symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit")))) {
      return ("{al_vec, " + xarErlQuoteList(tail(q), kw, null) + "}");
    } else {
      return xarErlQuoteList(q, kw, null);
    }
  } else {
    return xarErlEscapeStr(formatSexp(q));
  }
}

/** Quasiquote renderer: tracks nesting depth so (unquote x) and (unquote-splicing xs) evaluate only at depth 1. */
export function xarErlQqListHasSpliceP(xs: unknown): unknown {
  if ((!pairp(xs))) {
    return null;
  } else if ((pairp(head(xs)) && symbolp(head(head(xs))) && al_eq(head(head(xs)), sym("unquote-splicing")))) {
    return true;
  } else {
    return xarErlQqListHasSpliceP(tail(xs));
  }
}

/**
 * Render a splice-free quasiquoted list as an Erlang `[...]` (or `[... | Tail]`) list expression while
 * threading quasiquote nesting depth.
 */
export function xarErlQqPlainList(xs: unknown, env: unknown, stbl: unknown, depth: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return [("[" + stringJoin(reverse(acc), ", ") + "]"), xarErlEnvUsed(env)];
  } else if (pairp(xs)) {
    const [s, u1] = xarErlRenderQqDepth(head(xs), env, stbl, depth);
    return xarErlQqPlainList(tail(xs), xarErlEnvWithUsed(env, u1), stbl, depth, cons(s, acc));
  } else {
    const [ts, u1] = xarErlRenderQqDepth(xs, env, stbl, depth);
    return [("[" + stringJoin(reverse(acc), ", ") + " | " + ts + "]"), u1];
  }
}

/**
 * Render a depth-1 quasiquoted list containing `unquote-splicing` by concatenating singleton lists and
 * spliced subexpressions with `++`.
 */
export function xarErlQqSpliceParts(xs: unknown, env: unknown, stbl: unknown, depth: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return [("(" + stringJoin(reverse(acc), " ++ ") + ")"), xarErlEnvUsed(env)];
  } else if (pairp(xs)) {
    const it = head(xs);
    if (((depth === 1n) &&
      pairp(it) &&
      symbolp(head(it)) &&
      al_eq(head(it), sym("unquote-splicing")) &&
      pairp(tail(it)))) {
      const [s, u1] = xarErlExpr(head(tail(it)), env, stbl, null, 0n);
      return xarErlQqSpliceParts(tail(xs), xarErlEnvWithUsed(env, u1), stbl, depth, cons(s, acc));
    } else {
      const [s, u1] = xarErlRenderQqDepth(it, env, stbl, depth);
      return xarErlQqSpliceParts(tail(xs), xarErlEnvWithUsed(env, u1), stbl, depth, cons(("[" + s + "]"), acc));
    }
  } else {
    const [ts, u1] = xarErlRenderQqDepth(xs, env, stbl, depth);
    return [("(" + stringJoin(reverse(cons(ts, acc)), " ++ ") + ")"), u1];
  }
}

/**
 * Render a quasiquoted template into Erlang expressions while tracking nesting depth so nested
 * quasiquotes emit `[quasiquote, ...]` / `[unquote, ...]` data rather than undefined calls.
 */
export function xarErlRenderQqDepth(q: unknown, env: unknown, stbl: unknown, depth: unknown): unknown {
  const kw = xarErlEnvKw(env);
  const u = xarErlEnvUsed(env);
  if ((q === null)) {
    return ["nil", u];
  } else if (al_eq(q, true)) {
    return ["true", u];
  } else if (numberp(q)) {
    return [al_str(q), u];
  } else if (f64p(q)) {
    return [xarErlF64Lit(q), u];
  } else if (stringp(q)) {
    return [xarErlEscapeStr(q), u];
  } else if (symbolp(q)) {
    return [xarErlAtomLit(al_str(q), kw), u];
  } else if (vecp(q)) {
    const [ls, u1] = xarErlQqPlainList(xarVecToList(q), env, stbl, depth, null);
    return [("al_vec(" + ls + ")"), u1];
  } else if (pairp(q)) {
    if ((symbolp(head(q)) && al_eq(head(q), sym("unquote")) && pairp(tail(q)))) {
      if ((depth === 1n)) {
        return xarErlExpr(head(tail(q)), env, stbl, null, 0n);
      } else {
        const [inner, u1] = xarErlRenderQqDepth(head(tail(q)), env, stbl, al_wrap((depth - 1n)));
        return [("[unquote, " + inner + "]"), u1];
      }
    } else if ((symbolp(head(q)) && al_eq(head(q), sym("unquote-splicing")) && pairp(tail(q)))) {
      if ((depth === 1n)) {
        return xarErlExpr(head(tail(q)), env, stbl, null, 0n);
      } else {
        const [inner, u1] = xarErlRenderQqDepth(head(tail(q)), env, stbl, al_wrap((depth - 1n)));
        return [("['unquote-splicing', " + inner + "]"), u1];
      }
    } else if ((symbolp(head(q)) && al_eq(head(q), sym("quasiquote")) && pairp(tail(q)))) {
      const [inner, u1] = xarErlRenderQqDepth(head(tail(q)), env, stbl, al_wrap((depth + 1n)));
      return [("[quasiquote, " + inner + "]"), u1];
    } else if ((symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit")))) {
      const [ls, u1] = xarErlQqPlainList(tail(q), env, stbl, depth, null);
      return [("al_vec(" + ls + ")"), u1];
    } else if (((depth === 1n) && al_truthy(xarErlQqListHasSpliceP(q)))) {
      return xarErlQqSpliceParts(q, env, stbl, depth, null);
    } else {
      return xarErlQqPlainList(q, env, stbl, depth, null);
    }
  } else {
    return [xarErlEscapeStr(formatSexp(q)), u];
  }
}

/** Render a top-level quasiquoted template (starting at nesting depth 1) into Erlang expressions. */
export function xarErlRenderQq(q: unknown, env: unknown, stbl: unknown): unknown {
  return xarErlRenderQqDepth(q, env, stbl, 1n);
}

/** Zero-allocation check whether an Alien head name is guaranteed to evaluate to an Erlang boolean. */
// local
function xarErlBoolHeadP(hn: string): boolean {
  if ((al_len(hn) === 0n)) {
    return null;
  } else {
    switch (al_at(hn, 0n)) {
      case 60n:
      {
        return (al_equal(hn, "<") || al_equal(hn, "<="));
      }
      case 62n:
      {
        return (al_equal(hn, ">") || al_equal(hn, ">="));
      }
      case 61n:
      {
        return al_equal(hn, "=");
      }
      case 102n:
      {
        return (
          al_equal(hn, "fx<") ||
          (
            al_equal(hn, "fx<=") ||
            (
              al_equal(hn, "fx>") ||
              (
                al_equal(hn, "fx>=") ||
                (
                  al_equal(hn, "fx=") ||
                  (
                    al_equal(hn, "f64<") ||
                    (
                      al_equal(hn, "f64>") ||
                      (
                        al_equal(hn, "f64<=") ||
                        (
                          al_equal(hn, "f64>=") ||
                          (
                            al_equal(hn, "f64=") ||
                            (
                              al_equal(hn, "f64p") ||
                              (al_equal(hn, "futurep") || (al_equal(hn, "f64-vecp") || al_equal(hn, "f32-vecp")))
                            )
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
      case 101n:
      {
        return (al_equal(hn, "eq") || al_equal(hn, "equal"));
      }
      case 110n:
      {
        return (al_equal(hn, "null") || (al_equal(hn, "not") || al_equal(hn, "numberp")));
      }
      case 112n:
      {
        return (al_equal(hn, "pairp") || al_equal(hn, "pidp"));
      }
      case 115n:
      {
        return (al_equal(hn, "symbolp") || al_equal(hn, "stringp"));
      }
      case 118n:
      {
        return al_equal(hn, "vecp");
      }
      case 109n:
      {
        return (al_equal(hn, "mapp") || al_equal(hn, "map-has"));
      }
      case 104n:
      {
        return al_equal(hn, "has");
      }
      case 105n:
      {
        return (al_equal(hn, "i64-vecp") || al_equal(hn, "i32-vecp"));
      }
      case 117n:
      {
        return al_equal(hn, "u8-vecp");
      }
      default:
      {
        return null;
      }
    }
  }
}

/** Determine whether an expression statically produces an Erlang boolean so `al_truthy(...)` wrapping can be omitted. */
export function xarErlStaticBoolP(expr: unknown, env: unknown): unknown {
  if (al_eq(expr, true)) {
    return al_bool((xarErlEnvRmap(env).get("t") === null));
  } else if ((!pairp(expr))) {
    return null;
  } else if ((!symbolp(head(expr)))) {
    return null;
  } else {
    const hn = al_str(head(expr));
    if ((!(xarErlEnvRmap(env).get(hn) === null))) {
      return null;
    } else if (al_truthy(xarStrEq2(hn, "and", "or"))) {
      return (al_truthy(xarProperListP(tail(expr))) ? xarErlAllStaticBoolP(tail(expr), env) : null);
    } else {
      return xarErlBoolHeadP(hn);
    }
  }
}

/** Check that every operand in an `and`/`or` argument list is statically boolean so Erlang `andalso`/`orelse` suffices. */
export function xarErlAllStaticBoolP(xs: unknown, env: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(xarErlStaticBoolP(head(xs), env))) {
    return xarErlAllStaticBoolP(tail(xs), env);
  } else {
    return null;
  }
}

/** Zero-allocation check whether an Alien operator lowers to a legal Erlang `when` guard expression in value position. */
// local
function xarErlGuardOpP(hn: string): boolean {
  if ((al_len(hn) === 0n)) {
    return null;
  } else {
    switch (al_at(hn, 0n)) {
      case 60n:
      {
        return (al_equal(hn, "<") || al_equal(hn, "<="));
      }
      case 62n:
      {
        return (al_equal(hn, ">") || al_equal(hn, ">="));
      }
      case 61n:
      {
        return al_equal(hn, "=");
      }
      case 43n:
      {
        return al_equal(hn, "+");
      }
      case 45n:
      {
        return al_equal(hn, "-");
      }
      case 42n:
      {
        return al_equal(hn, "*");
      }
      case 101n:
      {
        return (al_equal(hn, "eq") || al_equal(hn, "equal"));
      }
      case 102n:
      {
        return (
          al_equal(hn, "fx<") ||
          (
            al_equal(hn, "fx<=") ||
            (
              al_equal(hn, "fx>") ||
              (
                al_equal(hn, "fx>=") ||
                (
                  al_equal(hn, "fx=") ||
                  (
                    al_equal(hn, "f64<") ||
                    (
                      al_equal(hn, "f64>") ||
                      (
                        al_equal(hn, "f64<=") ||
                        (
                          al_equal(hn, "f64>=") ||
                          (
                            al_equal(hn, "f64=") ||
                            (al_equal(hn, "f64+") || (al_equal(hn, "f64-") || al_equal(hn, "f64*")))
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
      default:
      {
        return null;
      }
    }
  }
}

/** Zero-allocation check whether a unary predicate head maps directly to a 1-arg Erlang guard BIF. */
// local
function xarErlGuardUnaryPredP(hn: string): boolean {
  return (
    al_equal(hn, "numberp") ||
    (
      al_equal(hn, "f64p") ||
      (
        al_equal(hn, "symbolp") ||
        (al_equal(hn, "mapp") || (al_equal(hn, "pidp") || al_equal(hn, "stringp")))
      )
    )
  );
}

/**
 * Recursively verify that every argument to a candidate Erlang guard operation is itself guard-safe
 * under the requested boolean-vs-value guard context.
 */
export function xarErlGuardArgsSafeInP(xs: unknown, env: unknown, boolCtx: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    return (
      al_truthy(xarErlGuardSafeInP(head(xs), env, boolCtx))
        ? xarErlGuardArgsSafeInP(tail(xs), env, boolCtx)
        : null
    );
  } else {
    return null;
  }
}

/**
 * Check whether an expression is safe in an Erlang `when` guard under `bool-ctx` (`t` for top-level
 * boolean guard position where `not`/`and`/`or` lower directly; `nil` for value position).
 */
export function xarErlGuardSafeInP(expr: unknown, env: unknown, boolCtx: unknown): unknown {
  if (((expr === null) || al_eq(expr, true) || numberp(expr) || f64p(expr) || stringp(expr))) {
    return true;
  } else if (symbolp(expr)) {
    return al_bool((!(xarErlEnvRmap(env).get(al_str(expr)) === null)));
  } else if ((pairp(expr) && symbolp(head(expr)))) {
    const hn = al_str(head(expr));
    const args = tail(expr);
    if (al_equal(hn, "quote")) {
      return true;
    } else if ((!(xarErlEnvRmap(env).get(hn) === null))) {
      return null;
    } else if (al_equal(hn, "not")) {
      return (
        al_truthy(boolCtx)
          ? ((xarProperListLen(args) === 1n) ? xarErlGuardSafeInP(head(args), env, true) : null)
          : null
      );
    } else if (al_truthy(xarStrEq2(hn, "and", "or"))) {
      return (
        al_truthy(boolCtx)
          ? (al_truthy(xarProperListP(args)) ? xarErlGuardArgsSafeInP(args, env, true) : null)
          : null
      );
    } else if ((al_equal(hn, "null") || al_equal(hn, "pairp") || al_equal(hn, "vecp"))) {
      return (
        (xarProperListLen(args) === 1n)
          ? (al_truthy(xarAtomExprP(head(args))) ? xarErlGuardSafeInP(head(args), env, null) : null)
          : null
      );
    } else if (al_truthy(xarErlGuardUnaryPredP(hn))) {
      return ((xarProperListLen(args) === 1n) ? xarErlGuardSafeInP(head(args), env, null) : null);
    } else if ((al_truthy(xarErlGuardOpP(hn)) && al_truthy(xarProperListP(args)))) {
      return xarErlGuardArgsSafeInP(args, env, null);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Check whether a `:when` guard expression can be emitted directly in an Erlang `when` clause without
 * violating BEAM guard restrictions.
 */
export function xarErlGuardSafeP(expr: unknown, env: unknown): unknown {
  return xarErlGuardSafeInP(expr, env, true);
}

/** Render a boolean condition expression (always evaluates to true/false) */
export function xarErlCondList(xs: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return [reverse(acc), xarErlEnvUsed(env)];
  } else {
    const [s, u1] = xarErlCond(head(xs), env, stbl);
    return xarErlCondList(tail(xs), xarErlEnvWithUsed(env, u1), stbl, cons(s, acc));
  }
}

/** Render an expression in Erlang boolean context using `not`/`andalso`/`orelse` and wrapping non-booleans in `al_truthy(...)`. */
export function xarErlCond(expr: unknown, env: unknown, stbl: unknown): unknown {
  const hn = ((pairp(expr) && symbolp(head(expr))) ? al_str(head(expr)) : "");
  const local = al_bool((!(xarErlEnvRmap(env).get(hn) === null)));
  const args = (pairp(expr) ? tail(expr) : null);
  const n = xarProperListLen(args);
  if (((!al_truthy(local)) && al_equal(hn, "not") && (n === 1n))) {
    const [s, u1] = xarErlCond(head(args), env, stbl);
    return [("(not " + s + ")"), u1];
  } else if (((!al_truthy(local)) && al_truthy(xarStrEq2(hn, "and", "or")) && (n >= 2n))) {
    const [parts, u1] = xarErlCondList(args, env, stbl, null);
    const op = (al_equal(hn, "and") ? "andalso" : "orelse");
    return [xarFmtBinChain(parts, op, "    ", 96n), u1];
  } else {
    const [s, u1] = xarErlExpr(expr, env, stbl, null, 0n);
    if (al_truthy(xarErlStaticBoolP(expr, env))) {
      return [s, u1];
    } else {
      return [("al_truthy(" + s + ")"), u1];
    }
  }
}

/** Render each operand of an `and`/`or` guard list in BEAM-legal Erlang `when` guard context. */
export function xarErlGuardExprList(xs: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return [reverse(acc), xarErlEnvUsed(env)];
  } else {
    const [s, u1] = xarErlGuardExpr(head(xs), env, stbl);
    return xarErlGuardExprList(tail(xs), xarErlEnvWithUsed(env, u1), stbl, cons(s, acc));
  }
}

/**
 * Render a guard-safe expression in Erlang `when` context without ever calling local `al_truthy(...)`,
 * using inline `((X =/= nil) andalso (X =/= false))` for non-statically-boolean subexpressions.
 */
export function xarErlGuardExpr(expr: unknown, env: unknown, stbl: unknown): unknown {
  const hn = ((pairp(expr) && symbolp(head(expr))) ? al_str(head(expr)) : "");
  const local = al_bool((!(xarErlEnvRmap(env).get(hn) === null)));
  const args = (pairp(expr) ? tail(expr) : null);
  const n = xarProperListLen(args);
  if (((!al_truthy(local)) && al_equal(hn, "not") && (n === 1n))) {
    const [s, u1] = xarErlGuardExpr(head(args), env, stbl);
    return [("(not " + s + ")"), u1];
  } else if (((!al_truthy(local)) && al_equal(hn, "and") && (n === 0n))) {
    return ["true", xarErlEnvUsed(env)];
  } else if (((!al_truthy(local)) && al_equal(hn, "or") && (n === 0n))) {
    return ["false", xarErlEnvUsed(env)];
  } else if (((!al_truthy(local)) && al_truthy(xarStrEq2(hn, "and", "or")) && (n === 1n))) {
    return xarErlGuardExpr(head(args), env, stbl);
  } else if (((!al_truthy(local)) && al_truthy(xarStrEq2(hn, "and", "or")) && (n >= 2n))) {
    const [parts, u1] = xarErlGuardExprList(args, env, stbl, null);
    const op = (al_equal(hn, "and") ? " andalso " : " orelse ");
    return [("(" + stringJoin(parts, op) + ")"), u1];
  } else {
    const [s, u1] = xarErlExpr(expr, env, stbl, null, 0n);
    if (al_truthy(xarErlStaticBoolP(expr, env))) {
      return [s, u1];
    } else {
      return [("((" + s + " =/= nil) andalso (" + s + " =/= false))"), u1];
    }
  }
}

/** Compute the Cartesian expansion of a pattern argument list so nested `(or ...)` patterns flatten into separate Erlang clauses. */
export function xarErlPatExpandList(pats: unknown, acc: unknown): unknown {
  if ((pats === null)) {
    return [reverse(acc)];
  } else {
    const alts = xarErlExpandOrPat(head(pats));
    return xarErlPatExpandListAlts(alts, tail(pats), acc, null);
  }
}

/** Helper folding each alternative of a head sub-pattern across the expanded tails of the remaining pattern arguments. */
export function xarErlPatExpandListAlts(alts: unknown, rem: unknown, acc: unknown, out: unknown): unknown {
  if ((alts === null)) {
    return out;
  } else {
    const sub = xarErlPatExpandList(rem, cons(head(alts), acc));
    return xarErlPatExpandListAlts(tail(alts), rem, acc, xarAppendFast(out, sub));
  }
}

/** Flatten all branches of an `(or p1 p2 ...)` pattern into a single list of expanded alternative patterns. */
export function xarErlExpandOrList(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xarErlExpandOrList(tail(xs), xarAppendFast(acc, xarErlExpandOrPat(head(xs))));
  }
}

/** Expand any `(or ...)` sub-patterns inside an Alien pattern into a list of concrete patterns Erlang `case`/`receive` accepts. */
export function xarErlExpandOrPat(pat: unknown): unknown {
  if ((!pairp(pat))) {
    return [pat];
  } else if ((symbolp(head(pat)) &&
    (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit"))))) {
    return [pat];
  } else if ((symbolp(head(pat)) && al_eq(head(pat), sym("or")) && al_truthy(xarProperListP(tail(pat))))) {
    if ((tail(pat) === null)) {
      return [sym("_")];
    } else {
      return xarErlExpandOrList(tail(pat), null);
    }
  } else if ((symbolp(head(pat)) && al_truthy(xarProperListP(tail(pat))))) {
    const argLists = xarErlPatExpandList(tail(pat), null);
    return xarErlPrependHead(head(pat), argLists, null);
  } else {
    return [pat];
  }
}

/** Re-attach a constructor head symbol to each expanded argument tuple produced by `(or ...)` pattern expansion. */
export function xarErlPrependHead(hd: unknown, argLists: unknown, acc: unknown): unknown {
  if ((argLists === null)) {
    return reverse(acc);
  } else {
    return xarErlPrependHead(hd, tail(argLists), cons(cons(hd, head(argLists)), acc));
  }
}

/** Render a sequence of sub-patterns into Erlang patterns while threading pattern-local variable bindings for non-linear checks. */
export function xarErlPatList(pats: unknown, env: unknown, stbl: unknown, isAdt: unknown, pvars: unknown, acc: unknown): unknown {
  if ((pats === null)) {
    return [reverse(acc), env, pvars];
  } else {
    const [ps, env1, pv1] = xarErlRenderPat(head(pats), env, stbl, isAdt, pvars);
    return xarErlPatList(tail(pats), env1, stbl, isAdt, pv1, cons(ps, acc));
  }
}

/** Render struct pattern fields as Erlang `#rec{field = Pat}` matches, omitting wildcard `_` slots. */
export function xarErlPatStructFields(fields: unknown, args: unknown, env: unknown, stbl: unknown, isAdt: unknown, pvars: unknown, kw: unknown, acc: unknown): unknown {
  if (((fields === null) || (args === null))) {
    return [reverse(acc), env, pvars];
  } else {
    const fname = xarErlAtomIdent(al_str(head(fields)), kw);
    const apat = head(args);
    if ((symbolp(apat) && al_equal(al_str(apat), "_"))) {
      return xarErlPatStructFields(tail(fields), tail(args), env, stbl, isAdt, pvars, kw, acc);
    } else {
      const [ps, env1, pv1] = xarErlRenderPat(apat, env, stbl, isAdt, pvars);
      return xarErlPatStructFields(tail(fields), tail(args), env1, stbl, isAdt, pv1, kw, cons((fname + " = " + ps), acc));
    }
  }
}

/** Render an Alien pattern (literals, variables, cons/list/vec, ADT tagged tuples, or `#record{}`) into native Erlang pattern syntax. */
export function xarErlRenderPat(pat: unknown, env: unknown, stbl: unknown, isAdt: unknown, pvars: unknown): unknown {
  const kw = xarErlEnvKw(env);
  if ((pat === null)) {
    return ["nil", env, pvars];
  } else if (al_eq(pat, true)) {
    return [(al_truthy(isAdt) ? "_" : "true"), env, pvars];
  } else if (numberp(pat)) {
    return [al_str(pat), env, pvars];
  } else if (f64p(pat)) {
    return [xarErlF64Lit(pat), env, pvars];
  } else if (stringp(pat)) {
    return [xarErlEscapeStr(pat), env, pvars];
  } else if (symbolp(pat)) {
    const nm = al_str(pat);
    if (al_equal(nm, "_")) {
      return ["_", env, pvars];
    } else if (al_equal(nm, "nil")) {
      return ["nil", env, pvars];
    } else if (al_equal(nm, "t")) {
      return [(al_truthy(isAdt) ? "_" : "true"), env, pvars];
    } else if (al_truthy(xarAdtZeroFieldInP(pat, env, stbl))) {
      const [_ak, _bk, vmem, _tm] = xarResolveAdtVar(nm, env, stbl);
      return [("{" + xarErlAdtTag(vmem, kw) + "}"), env, pvars];
    } else if ((!(pvars.get(nm) === null))) {
      return [pvars.get(nm), env, pvars];
    } else {
      const [vnm, env1] = xarErlAllocVar(pat, env);
      return [vnm, env1, mapPut(pvars, nm, vnm)];
    }
  } else if ((!pairp(pat))) {
    return ["_", env, pvars];
  } else if ((symbolp(head(pat)) && al_eq(head(pat), sym("quote")))) {
    return [xarErlRenderQuote((pairp(tail(pat)) ? head(tail(pat)) : null), kw), env, pvars];
  } else if ((symbolp(head(pat)) && al_eq(head(pat), sym("__xa_vec_lit")))) {
    const [els, env1, pv1] = xarErlPatList(tail(pat), env, stbl, isAdt, pvars, null);
    return [("{al_vec, [" + stringJoin(els, ", ") + "]}"), env1, pv1];
  } else if (symbolp(head(pat))) {
    const hn = al_str(head(pat));
    const args = tail(pat);
    if ((al_equal(hn, "cons") && (xarProperListLen(args) === 2n))) {
      const [hs, env1, pv1] = xarErlRenderPat(head(args), env, stbl, isAdt, pvars);
      const [ts, env2, pv2] = xarErlRenderPat(head(tail(args)), env1, stbl, isAdt, pv1);
      return [("[" + hs + " | " + ts + "]"), env2, pv2];
    } else if (al_equal(hn, "list")) {
      const [els, env1, pv1] = xarErlPatList(args, env, stbl, isAdt, pvars, null);
      return [("[" + stringJoin(els, ", ") + "]"), env1, pv1];
    } else if (al_equal(hn, "vec")) {
      const [els, env1, pv1] = xarErlPatList(args, env, stbl, isAdt, pvars, null);
      return [("{al_vec, [" + stringJoin(els, ", ") + "]}"), env1, pv1];
    } else if (al_truthy(xarAdtCtorHeadP(hn, env, stbl))) {
      const [_ak, _bk, vmem, _tm] = xarResolveAdtVar(hn, env, stbl);
      const [els, env1, pv1] = xarErlPatList(args, env, stbl, isAdt, pvars, null);
      const tag = xarErlAdtTag(vmem, kw);
      if ((els === null)) {
        return [("{" + tag + "}"), env1, pv1];
      } else {
        return [("{" + tag + ", " + stringJoin(els, ", ") + "}"), env1, pv1];
      }
    } else if (al_truthy(xarStblHasInP(hn, env, stbl))) {
      const rname = xarErlStructRecName(hn, env, stbl);
      const fields = xarStblGetFieldsIn(hn, env, stbl);
      const [fls, env1, pv1] = xarErlPatStructFields(fields, args, env, stbl, isAdt, pvars, kw, null);
      return [("#" + rname + "{" + stringJoin(fls, ", ") + "}"), env1, pv1];
    } else {
      return ["_", env, pvars];
    }
  } else {
    return ["_", env, pvars];
  }
}

/** Render a list of argument expressions into Erlang expression strings while threading the used-variable set. */
export function xarErlExprList(xs: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return [reverse(acc), xarErlEnvUsed(env)];
  } else if (pairp(xs)) {
    const [s, u1] = xarErlExpr(head(xs), env, stbl, null, 0n);
    return xarErlExprList(tail(xs), xarErlEnvWithUsed(env, u1), stbl, cons(s, acc));
  } else {
    const [s, u1] = xarErlExpr(xs, env, stbl, null, 0n);
    return [reverse(cons(s, acc)), u1];
  }
}

/** Left-fold rendered operands with an Erlang binary infix operator, parenthesizing each step to preserve Lisp precedence. */
export function xarErlFoldBin(op: unknown, vals: unknown, acc: unknown): unknown {
  if ((vals === null)) {
    return acc;
  } else {
    return xarErlFoldBin(op, tail(vals), ("(" + acc + " " + op + " " + head(vals) + ")"));
  }
}

/** Expand 2+ comparison operands into pairwise Erlang `andalso`-chained comparisons. */
export function xarErlFoldCmp(op: unknown, vals: unknown, acc: unknown): unknown {
  if (((vals === null) || (tail(vals) === null))) {
    if ((acc === null)) {
      return "true";
    } else if ((tail(acc) === null)) {
      return head(acc);
    } else {
      return ("(" + stringJoin(reverse(acc), " andalso ") + ")");
    }
  } else {
    return xarErlFoldCmp(op, tail(vals), cons(("(" + head(vals) + " " + op + " " + head(tail(vals)) + ")"), acc));
  }
}

/** Map Alien arithmetic and bitwise primitives to Erlang infix operators (`+`, `-`, `*`, `/`, `band`, `bor`, `bxor`, `bsl`, `bsr`). */
export function xarErlInfixOp(hn: unknown): unknown {
  if ((al_equal(hn, "+") || al_equal(hn, "fx+") || al_equal(hn, "f64+"))) {
    return "+";
  } else if ((al_equal(hn, "-") || al_equal(hn, "fx-") || al_equal(hn, "f64-"))) {
    return "-";
  } else if ((al_equal(hn, "*") || al_equal(hn, "fx*") || al_equal(hn, "f64*"))) {
    return "*";
  } else if (al_equal(hn, "f64/")) {
    return "/";
  } else if (al_equal(hn, "fxand")) {
    return "band";
  } else if (al_equal(hn, "fxor")) {
    return "bor";
  } else if (al_equal(hn, "fxxor")) {
    return "bxor";
  } else if (al_equal(hn, "fxshl")) {
    return "bsl";
  } else if (al_equal(hn, "fxshr")) {
    return "bsr";
  } else {
    return null;
  }
}

/** Map Alien ordering and equality primitives to Erlang comparison operators (`<`, `=<`, `>`, `>=`, `==`, `=:=`). */
export function xarErlCmpOp(hn: unknown): unknown {
  if ((al_equal(hn, "<") || al_equal(hn, "fx<") || al_equal(hn, "f64<"))) {
    return "<";
  } else if ((al_equal(hn, "<=") || al_equal(hn, "fx<=") || al_equal(hn, "f64<="))) {
    return "=<";
  } else if ((al_equal(hn, ">") || al_equal(hn, "fx>") || al_equal(hn, "f64>"))) {
    return ">";
  } else if ((al_equal(hn, ">=") || al_equal(hn, "fx>=") || al_equal(hn, "f64>="))) {
    return ">=";
  } else if ((al_equal(hn, "=") || al_equal(hn, "f64="))) {
    return "==";
  } else if ((al_equal(hn, "fx=") || al_equal(hn, "eq") || al_equal(hn, "equal"))) {
    return "=:=";
  } else {
    return null;
  }
}

/** Render sequence of expressions (progn / body). If in-seq is nil and >1 expr, wrap in begin..end. */
export function xarErlRenderSeqItems(exprs: unknown, env: unknown, stbl: unknown, lvl: unknown, acc: unknown): unknown {
  if ((exprs === null)) {
    return [reverse(acc), xarErlEnvUsed(env)];
  } else {
    const isLast = al_bool((tail(exprs) === null));
    const [s, u1] = xarErlExpr(head(exprs), env, stbl, isLast, lvl);
    return xarErlRenderSeqItems(tail(exprs), xarErlEnvWithUsed(env, u1), stbl, lvl, cons(s, acc));
  }
}

/** Render a sequence of expressions as comma-separated Erlang statements, wrapping multi-expression bodies in `begin ... end` when needed. */
export function xarErlRenderBody(exprs: unknown, env: unknown, stbl: unknown, inSeq: unknown, lvl: unknown): unknown {
  const pad = xarIndent(lvl);
  if ((exprs === null)) {
    return ["nil", xarErlEnvUsed(env)];
  } else if ((tail(exprs) === null)) {
    return xarErlExpr(head(exprs), env, stbl, inSeq, lvl);
  } else {
    const [items, u1] = xarErlRenderSeqItems(exprs, env, stbl, (al_truthy(inSeq) ? lvl : al_wrap((lvl + 1n))), null);
    const sep = (",\n" + xarIndent((al_truthy(inSeq) ? lvl : al_wrap((lvl + 1n)))));
    if (al_truthy(inSeq)) {
      return [stringJoin(items, sep), u1];
    } else {
      return [("begin\n" + xarIndent(al_wrap((lvl + 1n))) + stringJoin(items, sep) + "\n" + pad + "end"), u1];
    }
  }
}

/** let / par-let (parallel RHS evaluation in outer-env, fresh LHS vars) */
export function xarErlLetPrep(bnds: unknown, outerEnv: unknown, bindEnv: unknown, stbl: unknown, lvl: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return [reverse(acc), bindEnv];
  } else {
    const b = head(bnds);
    const lhs = (pairp(b) ? head(b) : b);
    const rhs = ((pairp(b) && pairp(tail(b))) ? head(tail(b)) : null);
    const [rstr, u1] = xarErlExpr(rhs, xarErlEnvWithUsed(outerEnv, xarErlEnvUsed(bindEnv)), stbl, null, lvl);
    const benv1 = xarErlEnvWithUsed(bindEnv, u1);
    const [sym_2, _ht, _ty] = xarSplitLetLhs(lhs);
    const [nm, benv2] = xarErlAllocVar(sym_2, benv1);
    return xarErlLetPrep(tail(bnds), outerEnv, benv2, stbl, lvl, cons((nm + " = " + rstr), acc));
  }
}

/** Render `(let ...)` / `(par-let ...)` in Erlang by evaluating RHS forms in the outer scope before binding fresh LHS variables. */
export function xarErlRenderLet(bnds: unknown, body: unknown, isPar: unknown, env: unknown, stbl: unknown, inSeq: unknown, lvl: unknown): unknown {
  if (((bnds === null) || (!al_truthy(xarProperListP(bnds))))) {
    return xarErlRenderBody(body, env, stbl, inSeq, lvl);
  } else {
    const ilvl = (al_truthy(inSeq) ? lvl : al_wrap((lvl + 1n)));
    const [assigns, env2] = xarErlLetPrep(bnds, env, env, stbl, ilvl, null);
    const [bstr, u2] = xarErlRenderBody(body, env2, stbl, true, ilvl);
    const pad = xarIndent(ilvl);
    const sep = (",\n" + pad);
    const cmt = (al_truthy(isPar) ? ("% par-let\n" + pad) : "");
    const seq = (cmt + stringJoin(assigns, sep) + sep + bstr);
    if (al_truthy(inSeq)) {
      return [seq, u2];
    } else {
      return [("begin\n" + pad + seq + "\n" + xarIndent(lvl) + "end"), u2];
    }
  }
}

/** let* (sequential bindings) */
export function xarErlLetstarLoop(bnds: unknown, env: unknown, stbl: unknown, lvl: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return [reverse(acc), env];
  } else {
    const b = head(bnds);
    const lhs = (pairp(b) ? head(b) : b);
    const rhs = ((pairp(b) && pairp(tail(b))) ? head(tail(b)) : null);
    const [rstr, u1] = xarErlExpr(rhs, env, stbl, null, lvl);
    const env1 = xarErlEnvWithUsed(env, u1);
    const [sym_2, _ht, _ty] = xarSplitLetLhs(lhs);
    const [nm, env2] = xarErlAllocVar(sym_2, env1);
    return xarErlLetstarLoop(tail(bnds), env2, stbl, lvl, cons((nm + " = " + rstr), acc));
  }
}

/** Render sequential `(let* ...)` bindings in Erlang, wrapping in `begin ... end` when outside a statement sequence. */
export function xarErlRenderLetstar(bnds: unknown, body: unknown, env: unknown, stbl: unknown, inSeq: unknown, lvl: unknown): unknown {
  if (((bnds === null) || (!al_truthy(xarProperListP(bnds))))) {
    return xarErlRenderBody(body, env, stbl, inSeq, lvl);
  } else {
    const ilvl = (al_truthy(inSeq) ? lvl : al_wrap((lvl + 1n)));
    const [assigns, env2] = xarErlLetstarLoop(bnds, env, stbl, ilvl, null);
    const [bstr, u2] = xarErlRenderBody(body, env2, stbl, true, ilvl);
    const pad = xarIndent(ilvl);
    const sep = (",\n" + pad);
    const seq = (stringJoin(assigns, sep) + sep + bstr);
    if (al_truthy(inSeq)) {
      return [seq, u2];
    } else {
      return [("begin\n" + pad + seq + "\n" + xarIndent(lvl) + "end"), u2];
    }
  }
}

/** bind / mv-let (multiple values via {values, A, B, ...}) */
export function xarErlBindVarsLoop(vars: unknown, env: unknown, acc: unknown): unknown {
  if ((vars === null)) {
    return [reverse(acc), env];
  } else {
    const [sym_2, _ht, _ty] = xarSplitLetLhs(head(vars));
    const [nm, env1] = xarErlAllocVar(sym_2, env);
    return xarErlBindVarsLoop(tail(vars), env1, cons(nm, acc));
  }
}

/** Render `(mv-let ...)` / `(bind ...)` in Erlang by pattern-matching single results or `{values, ...}` tuples. */
export function xarErlRenderMvlet(vars: unknown, prod: unknown, body: unknown, env: unknown, stbl: unknown, inSeq: unknown, lvl: unknown): unknown {
  const ilvl = (al_truthy(inSeq) ? lvl : al_wrap((lvl + 1n)));
  const [pstr, u1] = xarErlExpr(prod, env, stbl, null, ilvl);
  const env1 = xarErlEnvWithUsed(env, u1);
  if (((vars === null) || (!al_truthy(xarProperListP(vars))))) {
    const [bstr, u2] = xarErlRenderBody(body, env1, stbl, true, ilvl);
    const pad = xarIndent(ilvl);
    const seq = ("_ = " + pstr + ",\n" + pad + bstr);
    if (al_truthy(inSeq)) {
      return [seq, u2];
    } else {
      return [("begin\n" + pad + seq + "\n" + xarIndent(lvl) + "end"), u2];
    }
  } else {
    const [vnames, env2] = xarErlBindVarsLoop(vars, env1, null);
    const [bstr, u2] = xarErlRenderBody(body, env2, stbl, true, ilvl);
    const pad = xarIndent(ilvl);
    const lhs = ((tail(vnames) === null) ? head(vnames) : ("{values, " + stringJoin(vnames, ", ") + "}"));
    const seq = (lhs + " = " + pstr + ",\n" + pad + bstr);
    if (al_truthy(inSeq)) {
      return [seq, u2];
    } else {
      return [("begin\n" + pad + seq + "\n" + xarIndent(lvl) + "end"), u2];
    }
  }
}

/** if / cond (using case ... of true -> ...; false -> ... end so ANY expression is valid!) */
export function xarErlFmtBranch(cpad: unknown, head_2: unknown, bstr: unknown, blvl: unknown): unknown {
  if (al_truthy(xarStrContainsP(bstr, "\n"))) {
    return (cpad + head_2 + " ->\n" + xarIndent(blvl) + bstr);
  } else {
    return (cpad + head_2 + " -> " + bstr);
  }
}

/** Render `(if ...)` as an Erlang `case <cond> of true -> ...; false -> ... end` so arbitrary expressions work in test position. */
export function xarErlRenderIf(tst: unknown, thn: unknown, els: unknown, env: unknown, stbl: unknown, lvl: unknown): unknown {
  const [cstr, u1] = xarErlCond(tst, env, stbl);
  const env1 = xarErlEnvWithUsed(env, u1);
  const clvl = al_wrap((lvl + 1n));
  const blvl = al_wrap((lvl + 2n));
  const pad = xarIndent(lvl);
  const cpad = xarIndent(al_wrap((lvl + 1n)));
  const [tstr, u2] = xarErlExpr(thn, env1, stbl, true, blvl);
  const [estr, u3] = xarErlExpr(els, xarErlEnvWithUsed(env1, u2), stbl, true, blvl);
  return [("case " + xarIndentCont(cstr, pad) + " of\n" + xarErlFmtBranch(cpad, "true", tstr, blvl) + ";\n" + xarErlFmtBranch(cpad, "false", estr, blvl) + "\n" + pad + "end"), u3];
}

/** Render `(cond ...)` clauses as nested Erlang `case` expressions, preserving single-eval test-only clauses and `t`/`else` defaults. */
export function xarErlRenderCondLoop(clauses: unknown, env: unknown, stbl: unknown, lvl: unknown): unknown {
  if ((clauses === null)) {
    return ["nil", xarErlEnvUsed(env)];
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarErlRenderCondLoop(rem, env, stbl, lvl);
    } else {
      const test = head(cl);
      const body = tail(cl);
      if (((al_eq(test, true) && (xarErlEnvRmap(env).get("t") === null)) ||
        (al_eq(test, sym("else")) && (xarErlEnvRmap(env).get("else") === null)) ||
        (pairp(test) && al_eq(head(test), sym("quote")) && al_eq(head(tail(test)), true)))) {
        if ((body === null)) {
          return ["true", xarErlEnvUsed(env)];
        } else {
          return xarErlRenderBody(body, env, stbl, true, lvl);
        }
      } else if ((body === null)) {
        const [ts, u1] = xarErlExpr(test, env, stbl, null, 0n);
        const [vnm, env1] = xarErlFreshTmp("AlCond", xarErlEnvWithUsed(env, u1));
        const [restS, u2] = xarErlRenderCondLoop(rem, env1, stbl, al_wrap((lvl + 1n)));
        const pad = xarIndent(lvl);
        const cpad = xarIndent(al_wrap((lvl + 1n)));
        return [("case " + ts + " of\n" + cpad + vnm + " when " + vnm + " =/= nil, " + vnm + " =/= false -> " + vnm + ";\n" + cpad + "_ -> " + restS + "\n" + pad + "end"), u2];
      } else {
        const [cstr, u1] = xarErlCond(test, env, stbl);
        const env1 = xarErlEnvWithUsed(env, u1);
        const clvl = al_wrap((lvl + 1n));
        const pad = xarIndent(lvl);
        const cpad = xarIndent(al_wrap((lvl + 1n)));
        const [bstr, u2] = xarErlRenderBody(body, env1, stbl, true, clvl);
        const [restS, u3] = xarErlRenderCondLoop(rem, xarErlEnvWithUsed(env1, u2), stbl, clvl);
        return [("case " + xarIndentCont(cstr, pad) + " of\n" + cpad + "true -> " + bstr + ";\n" + cpad + "false -> " + restS + "\n" + pad + "end"), u3];
      }
    }
  }
}

/** Format an Erlang delimited list or argument list (never emitting a trailing comma) aligned to indent LVL. */
export function xarErlFmtDelim(open: string, close: string, items: XarStrlist, lvl: bigint, limit: bigint): string {
  return xarIndentCont(xarFmtDelim(open, close, items, "    ", null, limit), xarIndent(lvl));
}

/** and / or in value position (preserves Alien deciding-operand semantics) */
export function xarErlRenderAndor(hn: unknown, args: unknown, env: unknown, stbl: unknown, lvl: unknown): unknown {
  const n = xarProperListLen(args);
  const pad = xarIndent(lvl);
  const cpad = xarIndent(al_wrap((lvl + 1n)));
  const bpad = xarIndent(al_wrap((lvl + 2n)));
  if ((n === 0n)) {
    return [(al_equal(hn, "and") ? "true" : "nil"), xarErlEnvUsed(env)];
  } else if ((n === 1n)) {
    return xarErlExpr(head(args), env, stbl, null, lvl);
  } else if (al_truthy(xarErlAllStaticBoolP(args, env))) {
    const [parts, u1] = xarErlExprList(args, env, stbl, null);
    const op = (al_equal(hn, "and") ? "andalso" : "orelse");
    return [xarIndentCont(xarFmtBinChain(parts, op, "    ", 96n), pad), u1];
  } else if (al_equal(hn, "and")) {
    const [cstr, u1] = xarErlCond(head(args), env, stbl);
    const [rstr, u2] = xarErlRenderAndor(hn, tail(args), xarErlEnvWithUsed(env, u1), stbl, al_wrap((lvl + 2n)));
    const inline = ("case " + cstr + " of true -> " + rstr + "; false -> nil end");
    if (((al_len(inline) <= 96n) && (stringFind(inline, "\n", 0n) < 0n))) {
      return [inline, u2];
    } else {
      return [("case " + xarIndentCont(cstr, pad) + " of\n" + cpad + "true ->\n" + bpad + rstr + ";\n" + cpad + "false -> nil\n" + pad + "end"), u2];
    }
  } else {
    const [fstr, u1] = xarErlExpr(head(args), env, stbl, null, lvl);
    const [vnm, env1] = xarErlFreshTmp("AlOr", xarErlEnvWithUsed(env, u1));
    const [rstr, u2] = xarErlRenderAndor(hn, tail(args), env1, stbl, al_wrap((lvl + 2n)));
    const inline = ("case " + fstr + " of " + vnm + " when " + vnm + " =/= nil, " + vnm + " =/= false -> " + vnm + "; _ -> " + rstr + " end");
    if (((al_len(inline) <= 96n) && (stringFind(inline, "\n", 0n) < 0n))) {
      return [inline, u2];
    } else {
      return [("case " + fstr + " of\n" + cpad + vnm + " when " + vnm + " =/= nil, " + vnm + " =/= false -> " + vnm + ";\n" + cpad + "_ ->\n" + bpad + rstr + "\n" + pad + "end"), u2];
    }
  }
}

/** case (Alien multi-key equality dispatch) */
export function xarErlCaseGuardList(vnm: unknown, keys: unknown, kw: unknown, acc: unknown): unknown {
  if ((!pairp(keys))) {
    return stringJoin(reverse(acc), "; ");
  } else {
    return xarErlCaseGuardList(vnm, tail(keys), kw, cons((vnm + " =:= " + xarErlRenderQuote(head(keys), kw)), acc));
  }
}

/** Render `(case ...)` datum arms into Erlang `case` clauses, using `when V =:= ...` guards for multi-key clauses and stopping at defaults. */
export function xarErlRenderCaseClauses(clauses: unknown, env: unknown, stbl: unknown, lvl: unknown, hasDef: unknown, acc: unknown): unknown {
  if (((clauses === null) || al_truthy(hasDef))) {
    const cpad = xarIndent(al_wrap((lvl + 1n)));
    const finalAcc = (al_truthy(hasDef) ? acc : cons((cpad + "_ -> nil"), acc));
    return [reverse(finalAcc), xarErlEnvUsed(env)];
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarErlRenderCaseClauses(rem, env, stbl, lvl, hasDef, acc);
    } else {
      const kpat = head(cl);
      const body = ((tail(cl) === null) ? [null] : tail(cl));
      const cpad = xarIndent(al_wrap((lvl + 1n)));
      const kw = xarErlEnvKw(env);
      if (al_truthy(xarCaseDefaultP(kpat))) {
        const [bstr, u1] = xarErlRenderBody(body, env, stbl, true, al_wrap((lvl + 1n)));
        return xarErlRenderCaseClauses(null, xarErlEnvWithUsed(env, u1), stbl, lvl, true, cons((cpad + "_ -> " + bstr), acc));
      } else if ((xarCaseKeys(kpat) === null)) {
        return xarErlRenderCaseClauses(rem, env, stbl, lvl, null, acc);
      } else {
        const keys = xarCaseKeys(kpat);
        if ((tail(keys) === null)) {
          const klit = xarErlRenderQuote(head(keys), kw);
          const [bstr, u1] = xarErlRenderBody(body, env, stbl, true, al_wrap((lvl + 1n)));
          return xarErlRenderCaseClauses(rem, xarErlEnvWithUsed(env, u1), stbl, lvl, null, cons((cpad + klit + " -> " + bstr), acc));
        } else {
          const [vnm, env1] = xarErlFreshTmp("AlCase", env);
          const grd = xarErlCaseGuardList(vnm, keys, kw, null);
          const [bstr, u1] = xarErlRenderBody(body, env1, stbl, true, al_wrap((lvl + 1n)));
          return xarErlRenderCaseClauses(rem, xarErlEnvWithUsed(env1, u1), stbl, lvl, null, cons((cpad + vnm + " when " + grd + " -> " + bstr), acc));
        }
      }
    }
  }
}

/** Render `(case ...)` as an Erlang `case <scrut> of ... end` expression, falling back to `nil` when clauses are empty. */
export function xarErlRenderCase(scrut: unknown, clauses: unknown, env: unknown, stbl: unknown, lvl: unknown): unknown {
  const [sstr, u1] = xarErlExpr(scrut, env, stbl, null, 0n);
  const env1 = xarErlEnvWithUsed(env, u1);
  const pad = xarIndent(lvl);
  if ((clauses === null)) {
    return [("begin _ = " + sstr + ", nil end"), u1];
  } else {
    const [cls, u2] = xarErlRenderCaseClauses(clauses, env1, stbl, lvl, null, null);
    return [("case " + sstr + " of\n" + stringJoin(cls, ";\n") + "\n" + pad + "end"), u2];
  }
}

/** match (Alien structural/ADT pattern matching with :when guards and or-patterns) */
export function xarErlPatIsWildP(pat: unknown, env: unknown, stbl: unknown, isAdt: unknown): unknown {
  if (al_eq(pat, sym("_"))) {
    return true;
  } else if (al_eq(pat, sym("else"))) {
    return true;
  } else if ((al_truthy(isAdt) && al_eq(pat, true))) {
    return true;
  } else if (symbolp(pat)) {
    const nm = al_str(pat);
    return (
      al_bool((!(al_equal(nm, "nil")))) &&
      (al_bool((!(al_equal(nm, "t")))) && al_bool((!(al_truthy(xarAdtZeroFieldInP(pat, env, stbl))))))
    );
  } else {
    return null;
  }
}

/** Emit Erlang `case` clauses for each expanded pattern alternative, placing guard-safe `:when` tests in `when` and user-call guards in body fallbacks. */
export function xarErlRenderMatchAlts(alts: unknown, hasG: unknown, guard: unknown, body: unknown, remClauses: unknown, env: unknown, stbl: unknown, isAdt: unknown, lvl: unknown, acc: unknown): unknown {
  if ((alts === null)) {
    return [acc, xarErlEnvUsed(env)];
  } else {
    const pat = head(alts);
    const cpad = xarIndent(al_wrap((lvl + 1n)));
    const [pstr, env1, _pv] = xarErlRenderPat(pat, env, stbl, isAdt, new Map());
    if ((!al_truthy(hasG))) {
      const [bstr, u2] = xarErlRenderBody(body, env1, stbl, true, al_wrap((lvl + 1n)));
      return xarErlRenderMatchAlts(tail(alts), hasG, guard, body, remClauses, xarErlEnvWithUsed(env, u2), stbl, isAdt, lvl, cons((cpad + pstr + " -> " + bstr), acc));
    } else if (al_truthy(xarErlGuardSafeP(guard, env1))) {
      const [gstr, u2] = xarErlGuardExpr(guard, env1, stbl);
      const [bstr, u3] = xarErlRenderBody(body, xarErlEnvWithUsed(env1, u2), stbl, true, al_wrap((lvl + 1n)));
      return xarErlRenderMatchAlts(tail(alts), hasG, guard, body, remClauses, xarErlEnvWithUsed(env, u3), stbl, isAdt, lvl, cons((cpad + pstr + " when " + gstr + " -> " + bstr), acc));
    } else {
      const [gstr, u2] = xarErlCond(guard, env1, stbl);
      const env2 = xarErlEnvWithUsed(env1, u2);
      const [bstr, u3] = xarErlRenderBody(body, env2, stbl, true, al_wrap((lvl + 2n)));
      const [vnm, env3] = xarErlFreshTmp("AlVal", xarErlEnvWithUsed(env, u3));
      const [fstr, u4] = (
  (remClauses === null)
    ? ["nil", xarErlEnvUsed(env3)]
    : xarErlRenderMatchOnVar(vnm, remClauses, env3, stbl, isAdt, al_wrap((lvl + 2n)))
);
      const pbind = (al_equal(pstr, "_") ? vnm : (pstr + " = " + vnm));
      const bpad = xarIndent(al_wrap((lvl + 2n)));
      const clS = (cpad + pbind + " ->\n" + bpad + "case " + gstr + " of\n" + bpad + "    true -> " + bstr + ";\n" + bpad + "    false -> " + fstr + "\n" + bpad + "end");
      return xarErlRenderMatchAlts(tail(alts), hasG, guard, body, remClauses, xarErlEnvWithUsed(env, u4), stbl, isAdt, lvl, cons(clS, acc));
    }
  }
}

/** Walk `(match ...)` clauses expanding `(or ...)` patterns, stopping after an unguarded wildcard, and appending `_ -> nil` if non-exhaustive. */
export function xarErlRenderMatchClauses(clauses: unknown, env: unknown, stbl: unknown, isAdt: unknown, lvl: unknown, hasWild: unknown, acc: unknown): unknown {
  if (((clauses === null) || al_truthy(hasWild))) {
    const cpad = xarIndent(al_wrap((lvl + 1n)));
    const finalAcc = (al_truthy(hasWild) ? acc : cons((cpad + "_ -> nil"), acc));
    return [reverse(finalAcc), xarErlEnvUsed(env)];
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarErlRenderMatchClauses(rem, env, stbl, isAdt, lvl, hasWild, acc);
    } else {
      const [pat, hasG, guard, rawBody] = xarSplitMatchClause(cl);
      const body = ((rawBody === null) ? [null] : rawBody);
      const alts = xarErlExpandOrPat(pat);
      const wildNow = ((!al_truthy(hasG)) ? xarErlPatIsWildP(pat, env, stbl, isAdt) : null);
      const [acc1, u1] = xarErlRenderMatchAlts(alts, hasG, guard, body, rem, env, stbl, isAdt, lvl, acc);
      return xarErlRenderMatchClauses((al_truthy(wildNow) ? null : rem), xarErlEnvWithUsed(env, u1), stbl, isAdt, lvl, wildNow, acc1);
    }
  }
}

/** Emit a fallback `case Var of ... end` over remaining match clauses when a non-guard-safe `:when` predicate evaluates false. */
export function xarErlRenderMatchOnVar(vnm: unknown, clauses: unknown, env: unknown, stbl: unknown, isAdt: unknown, lvl: unknown): unknown {
  const pad = xarIndent(lvl);
  const [cls, u1] = xarErlRenderMatchClauses(clauses, env, stbl, isAdt, lvl, null, null);
  return [("case " + vnm + " of\n" + stringJoin(cls, ";\n") + "\n" + pad + "end"), u1];
}

/** Render `(match ...)` as a native Erlang `case` expression with ADT-aware pattern matching and `:when` guards. */
export function xarErlRenderMatch(scrut: unknown, clauses: unknown, env: unknown, stbl: unknown, lvl: unknown): unknown {
  const [sstr, u1] = xarErlExpr(scrut, env, stbl, null, 0n);
  const env1 = xarErlEnvWithUsed(env, u1);
  const pad = xarIndent(lvl);
  if ((clauses === null)) {
    return [("begin _ = " + sstr + ", nil end"), u1];
  } else {
    const isAdt = xarMatchAdtInP(clauses, env1, stbl);
    const [cls, u2] = xarErlRenderMatchClauses(clauses, env1, stbl, isAdt, lvl, null, null);
    return [("case " + sstr + " of\n" + stringJoin(cls, ";\n") + "\n" + pad + "end"), u2];
  }
}

/** recv-match -> native Erlang `receive ... after ... end`! */
export function xarErlFindWildClause(clauses: unknown, env: unknown, stbl: unknown, isAdt: unknown): unknown {
  if ((clauses === null)) {
    return null;
  } else {
    const cl = head(clauses);
    if (pairp(cl)) {
      const [pat, hasG, _g, rawBody] = xarSplitMatchClause(cl);
      if (((!al_truthy(hasG)) && al_truthy(xarErlPatIsWildP(pat, env, stbl, isAdt)))) {
        if ((rawBody === null)) {
          return [null];
        } else {
          return rawBody;
        }
      } else {
        return xarErlFindWildClause(tail(clauses), env, stbl, isAdt);
      }
    } else {
      return xarErlFindWildClause(tail(clauses), env, stbl, isAdt);
    }
  }
}

/** Emit Erlang `receive` clauses for expanded `recv-match` patterns, falling back to a body check when a `:when` guard calls user functions. */
export function xarErlRenderRecvAlts(alts: unknown, hasG: unknown, guard: unknown, body: unknown, wildBody: unknown, env: unknown, stbl: unknown, isAdt: unknown, lvl: unknown, acc: unknown): unknown {
  if ((alts === null)) {
    return [acc, xarErlEnvUsed(env)];
  } else {
    const pat = head(alts);
    const cpad = xarIndent(al_wrap((lvl + 1n)));
    const [pstr, env1, _pv] = xarErlRenderPat(pat, env, stbl, isAdt, new Map());
    if ((!al_truthy(hasG))) {
      const [bstr, u2] = xarErlRenderBody(body, env1, stbl, true, al_wrap((lvl + 1n)));
      return xarErlRenderRecvAlts(tail(alts), hasG, guard, body, wildBody, xarErlEnvWithUsed(env, u2), stbl, isAdt, lvl, cons((cpad + pstr + " -> " + bstr), acc));
    } else if (al_truthy(xarErlGuardSafeP(guard, env1))) {
      const [gstr, u2] = xarErlGuardExpr(guard, env1, stbl);
      const [bstr, u3] = xarErlRenderBody(body, xarErlEnvWithUsed(env1, u2), stbl, true, al_wrap((lvl + 1n)));
      return xarErlRenderRecvAlts(tail(alts), hasG, guard, body, wildBody, xarErlEnvWithUsed(env, u3), stbl, isAdt, lvl, cons((cpad + pstr + " when " + gstr + " -> " + bstr), acc));
    } else {
      const [gstr, u2] = xarErlCond(guard, env1, stbl);
      const env2 = xarErlEnvWithUsed(env1, u2);
      const [bstr, u3] = xarErlRenderBody(body, env2, stbl, true, al_wrap((lvl + 2n)));
      const [fstr, u4] = (
  (!(wildBody === null))
    ? xarErlRenderBody(wildBody, xarErlEnvWithUsed(env, u3), stbl, true, al_wrap((lvl + 2n)))
    : ["error(invalid_message)", u3]
);
      const bpad = xarIndent(al_wrap((lvl + 2n)));
      const clS = (cpad + pstr + " ->\n" + bpad + "case " + gstr + " of\n" + bpad + "    true -> " + bstr + ";\n" + bpad + "    false -> " + fstr + "\n" + bpad + "end");
      return xarErlRenderRecvAlts(tail(alts), hasG, guard, body, wildBody, xarErlEnvWithUsed(env, u4), stbl, isAdt, lvl, cons(clS, acc));
    }
  }
}

/** Walk `recv-match` pattern clauses, expanding `(or ...)` patterns and rendering each into Erlang `receive` arms. */
export function xarErlRenderRecvClauses(clauses: unknown, wildBody: unknown, env: unknown, stbl: unknown, isAdt: unknown, lvl: unknown, acc: unknown): unknown {
  if ((clauses === null)) {
    return [reverse(acc), xarErlEnvUsed(env)];
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarErlRenderRecvClauses(rem, wildBody, env, stbl, isAdt, lvl, acc);
    } else {
      const [pat, hasG, guard, rawBody] = xarSplitMatchClause(cl);
      const body = ((rawBody === null) ? [null] : rawBody);
      const alts = xarErlExpandOrPat(pat);
      const [acc1, u1] = xarErlRenderRecvAlts(alts, hasG, guard, body, wildBody, env, stbl, isAdt, lvl, acc);
      return xarErlRenderRecvClauses(rem, wildBody, xarErlEnvWithUsed(env, u1), stbl, isAdt, lvl, acc1);
    }
  }
}

/** Render `(recv-match ...)` as a native Erlang `receive ... [after Timeout -> ...] end` block. */
export function xarErlRenderRecvMatch(args: unknown, env: unknown, stbl: unknown, lvl: unknown): unknown {
  const [pcls, hasAfter, toE, abody] = xarSplitRecvClauses(args, null);
  if (((pcls === null) && (!al_truthy(hasAfter)))) {
    return ["nil", xarErlEnvUsed(env)];
  } else {
    const isAdt = xarMatchAdtInP(pcls, env, stbl);
    const wildBody = xarErlFindWildClause(pcls, env, stbl, isAdt);
    const pad = xarIndent(lvl);
    const cpad = xarIndent(al_wrap((lvl + 1n)));
    const [cls, u1] = xarErlRenderRecvClauses(pcls, wildBody, env, stbl, isAdt, lvl, null);
    const env1 = xarErlEnvWithUsed(env, u1);
    const pstr = ((cls === null) ? "" : ("\n" + stringJoin(cls, ";\n")));
    if ((!al_truthy(hasAfter))) {
      return [("receive" + pstr + "\n" + pad + "end"), u1];
    } else {
      const [tstr, u2] = xarErlExpr(toE, env1, stbl, null, 0n);
      const [astr, u3] = xarErlRenderBody(abody, xarErlEnvWithUsed(env1, u2), stbl, true, al_wrap((lvl + 1n)));
      return [("receive" + pstr + "\n" + pad + "after " + tstr + " ->\n" + cpad + astr + "\n" + pad + "end"), u3];
    }
  }
}

/** Pair alternating key/value expressions into `K => V` entries for an Erlang `#{...}` map literal. */
export function xarErlMapPairs(vals: XarStrlist, acc: XarStrlist): XarStrlist {
  if ((vals === null)) {
    return reverse(acc);
  } else {
    const k = head(vals);
    const v = al_list_head_or(tail(vals), "nil");
    const rem = (pairp(tail(vals)) ? tail(tail(vals)) : null);
    return xarErlMapPairs(rem, cons((k + " => " + v), acc));
  }
}

/** Render `(spawn fn [args])` as an Erlang `spawn(fun() -> ... end)` expression, unboxing literal `(list ...)` arg lists directly. */
export function xarErlRenderSpawn(args: unknown, env: unknown, stbl: unknown): unknown {
  const n = xarProperListLen(args);
  if ((n === 0n)) {
    return ["spawn(fun() -> nil end)", xarErlEnvUsed(env)];
  } else if ((n === 1n)) {
    const fnE = head(args);
    if ((symbolp(fnE) && (xarErlEnvRmap(env).get(al_str(fnE)) === null))) {
      return [("spawn(fun() -> " + xarErlResolveCallTarget(al_str(fnE), env, stbl) + "() end)"), xarErlEnvUsed(env)];
    } else {
      const [fs, u1] = xarErlExpr(fnE, env, stbl, null, 0n);
      return [("spawn(fun() -> (" + fs + ")() end)"), u1];
    }
  } else {
    const fnE = head(args);
    const alst = head(tail(args));
    if ((pairp(alst) &&
      symbolp(head(alst)) &&
      al_eq(head(alst), sym("list")) &&
      al_truthy(xarProperListP(tail(alst))))) {
      const [avals, u1] = xarErlExprList(tail(alst), env, stbl, null);
      if ((symbolp(fnE) && (xarErlEnvRmap(env).get(al_str(fnE)) === null))) {
        return [("spawn(fun() -> " + xarErlResolveCallTarget(al_str(fnE), env, stbl) + "(" + stringJoin(avals, ", ") + ") end)"), u1];
      } else {
        const [fs, u2] = xarErlExpr(fnE, xarErlEnvWithUsed(env, u1), stbl, null, 0n);
        return [("spawn(fun() -> (" + fs + ")(" + stringJoin(avals, ", ") + ") end)"), u2];
      }
    } else {
      const [fs, u1] = xarErlExpr(fnE, env, stbl, null, 0n);
      const [as, u2] = xarErlExpr(alst, xarErlEnvWithUsed(env, u1), stbl, null, 0n);
      return [("spawn(fun() -> al_apply(" + fs + ", " + as + ") end)"), u2];
    }
  }
}

/** Render any Alien expression to Erlang syntax (atoms, vars, zero-field ADTs, `defvar` thunks, `fun f/n` refs, higher-order calls) threading used vars. */
export function xarErlExpr(expr: unknown, env: unknown, stbl: unknown, inSeq: unknown, lvl: unknown): unknown {
  const kw = xarErlEnvKw(env);
  const u = xarErlEnvUsed(env);
  if ((expr === null)) {
    return ["nil", u];
  } else if ((al_eq(expr, true) && (xarErlEnvRmap(env).get("t") === null))) {
    return ["true", u];
  } else if (numberp(expr)) {
    return [al_str(expr), u];
  } else if (f64p(expr)) {
    return [xarErlF64Lit(expr), u];
  } else if (stringp(expr)) {
    return [xarErlEscapeStr(expr), u];
  } else if (symbolp(expr)) {
    const raw = al_str(expr);
    const lhit = xarErlEnvRmap(env).get(raw);
    if ((!(lhit === null))) {
      return [lhit, u];
    } else if (al_equal(raw, "nil")) {
      return ["nil", u];
    } else if (al_equal(raw, "t")) {
      return ["true", u];
    } else if (al_truthy(xarAdtZeroFieldInP(expr, env, stbl))) {
      const [_ak, _bk, vmem, _tm] = xarResolveAdtVar(raw, env, stbl);
      return [("{" + xarErlAdtTag(vmem, kw) + "}"), u];
    } else if ((!(xarErlLookupVarDef(raw, env) === null))) {
      return [(xarErlLookupVarDef(raw, env) + "()"), u];
    } else if ((!(xarErlLookupFunEntry(raw, env, stbl) === null))) {
      const fe = xarErlLookupFunEntry(raw, env, stbl);
      return [("fun " + head(fe) + "/" + al_str(tail(fe))), u];
    } else {
      return [xarErlAtomLit(raw, kw), u];
    }
  } else if ((!pairp(expr))) {
    return [xarErlEscapeStr(formatSexp(expr)), u];
  } else if ((!symbolp(head(expr)))) {
    const [fs, u1] = xarErlExpr(head(expr), env, stbl, null, 0n);
    const [avals, u2] = xarErlExprList(tail(expr), xarErlEnvWithUsed(env, u1), stbl, null);
    return [("(" + fs + ")(" + stringJoin(avals, ", ") + ")"), u2];
  } else {
    return xarErlCallExpr(expr, env, stbl, inSeq, lvl);
  }
}

/** Render one `xar-cge-m-cond` dispatch row as `pre` + comma-joined Erlang arguments + `suf`, threading used vars. */
// local
function xarErlMCall(pre: unknown, suf: unknown, args: unknown, env: unknown, stbl: unknown): unknown {
  const [avals, u1] = xarErlExprList(args, env, stbl, null);
  return [(pre + stringJoin(avals, ", ") + suf), u1];
}

/** Dispatch symbol-headed call expressions to Erlang special forms, actors, arithmetic, type predicates, collections, ADTs, or function calls. */
export function xarErlCallExpr(expr: unknown, env: unknown, stbl: unknown, inSeq: unknown, lvl: unknown): unknown {
  const hd = head(expr);
  const args = tail(expr);
  const hn = al_str(hd);
  const n = xarProperListLen(args);
  const kw = xarErlEnvKw(env);
  const u = xarErlEnvUsed(env);
  const lhit = xarErlEnvRmap(env).get(hn);
  return xarCgeMCond(
    hn,
    n,
    xarErlMCall(args, env, stbl),
    (al_bool((!al_truthy(xarSpecialHeadP(hn)))) && al_bool((!(lhit === null))))(
      (() => {
        const [avals0, u1] = xarErlExprList(args, env, stbl, null);
        const avals = xarErlPackRestArgs(avals0, xarLamvarCallK(hd, stbl));
        return [(lhit + "(" + stringJoin(avals, ", ") + ")"), u1];
      })()
    ),
    (al_equal(hn, "quote"))([(pairp(args) ? xarIndentCont(xarErlRenderQuote(head(args), kw), xarIndent(lvl)) : "nil"), u]),
    (al_equal(hn, "quasiquote"))((pairp(args) ? xarErlRenderQq(head(args), env, stbl) : ["nil", u])),
    (al_equal(hn, "__xa_vec_lit"))(
      (() => {
        const [avals, u1] = xarErlExprList(args, env, stbl, null);
        return [xarErlFmtDelim("al_vec([", "])", avals, lvl, 100n), u1];
      })()
    ),
    (al_equal(hn, "->>"))(xarErlExpr(xarDesugarThread(args, env), env, stbl, inSeq, lvl)),
    (al_equal(hn, "if"))(
      (
        (n < 2n)
          ? ["nil", u]
          : xarErlRenderIf(head(args), head(tail(args)), ((n >= 3n) ? head(tail(tail(args))) : null), env, stbl, lvl)
      )
    ),
    (al_equal(hn, "cond"))(xarErlRenderCondLoop(args, env, stbl, lvl)),
    (xarStrEq2(hn, "and", "or"))(xarErlRenderAndor(hn, args, env, stbl, lvl)),
    (al_equal(hn, "not") && al_bool((n === 1n)))(
      (() => {
        const [s, u1] = xarErlCond(head(args), env, stbl);
        return [("(not " + s + ")"), u1];
      })()
    ),
    (xarStrEq2(hn, "let", "par-let"))(
      (
        (!pairp(args))
          ? ["nil", u]
          : xarErlRenderLet(head(args), ((tail(args) === null) ? [null] : tail(args)), al_equal(hn, "par-let"), env, stbl, inSeq, lvl)
      )
    ),
    (al_equal(hn, "let*"))(
      (
        (!pairp(args))
          ? ["nil", u]
          : xarErlRenderLetstar(head(args), ((tail(args) === null) ? [null] : tail(args)), env, stbl, inSeq, lvl)
      )
    ),
    (xarStrEq2(hn, "bind", "mv-let"))(
      (
        (n < 2n)
          ? ["nil", u]
          : xarErlRenderMvlet(head(args), head(tail(args)), ((tail(tail(args)) === null) ? [null] : tail(tail(args))), env, stbl, inSeq, lvl)
      )
    ),
    (al_equal(hn, "progn"))(xarErlRenderBody(args, env, stbl, inSeq, lvl)),
    (al_equal(hn, "with-arena"))(
      (() => {
        const ilvl = (al_truthy(inSeq) ? lvl : al_wrap((lvl + 1n)));
        const [bstr, u1] = xarErlRenderBody(args, env, stbl, true, ilvl);
        if (al_truthy(inSeq)) {
          return [("% with-arena\n" + xarIndent(ilvl) + bstr), u1];
        } else {
          return [("begin\n" + xarIndent(ilvl) + "% with-arena\n" + xarIndent(ilvl) + bstr + "\n" + xarIndent(lvl) + "end"), u1];
        }
      })()
    ),
    (al_equal(hn, "case"))(((!pairp(args)) ? ["nil", u] : xarErlRenderCase(head(args), tail(args), env, stbl, lvl))),
    (al_equal(hn, "match"))(((!pairp(args)) ? ["nil", u] : xarErlRenderMatch(head(args), tail(args), env, stbl, lvl))),
    "self"(0n, "self"),
    (al_equal(hn, "spawn"))(xarErlRenderSpawn(args, env, stbl)),
    ("erlang:monitor(process, ")(")")(1n, "monitor"),
    "erlang:demonitor"(1n, "demonitor"),
    (al_equal(hn, "send") && al_bool((n === 2n)))(
      (() => {
        const [p, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
        const [m, u2] = xarErlExpr(head(tail(args)), xarErlEnvWithUsed(env, u1), stbl, null, 0n);
        return [("(" + p + " ! " + m + ")"), u2];
      })()
    ),
    (al_equal(hn, "recv") && al_bool((n === 0n)))(
      (() => {
        const [mv, env1] = xarErlFreshTmp("AlMsg", env);
        return [("receive " + mv + " -> " + mv + " end"), xarErlEnvUsed(env1)];
      })()
    ),
    (al_equal(hn, "recv-timeout") && al_bool((n === 1n)))(
      (() => {
        const [ms, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
        const [mv, env1] = xarErlFreshTmp("AlMsg", xarErlEnvWithUsed(env, u1));
        return [("receive " + mv + " -> " + mv + " after " + ms + " -> nil end"), xarErlEnvUsed(env1)];
      })()
    ),
    (al_equal(hn, "recv-match"))(xarErlRenderRecvMatch(args, env, stbl, lvl)),
    (al_equal(hn, "lambda"))(
      (() => {
        const params = (pairp(args) ? head(args) : null);
        const rest = ((pairp(args) && pairp(tail(args))) ? tail(args) : [null]);
        const [_hasRet, _retTy, body] = xarSplitDefunBody(rest);
        const [pnames, _pt, _pr, _pu, env1] = xarErlBindParamsEx(params, null, env, stbl, null, null, null, null);
        const [bstr, u1] = xarErlRenderBody(body, env1, stbl, true, al_wrap((lvl + 1n)));
        return [("fun(" + stringJoin(pnames, ", ") + ") -> " + bstr + " end"), u1];
      })()
    ),
    (al_equal(hn, "funcall") && al_bool((n >= 1n)))(
      (() => {
        const [fs, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
        const [avals0, u2] = xarErlExprList(tail(args), xarErlEnvWithUsed(env, u1), stbl, null);
        const fcall = (
          (symbolp(head(args)) && (!(xarErlEnvRmap(env).get(al_str(head(args))) === null)))
            ? fs
            : ("(" + fs + ")")
        );
        const avals = xarErlPackRestArgs(avals0, xarLamvarCallK(head(args), stbl));
        return [(fcall + "(" + stringJoin(avals, ", ") + ")"), u2];
      })()
    ),
    "al_apply"(2n, "apply"),
    (al_equal(hn, "values"))(
      (() => {
        const [avals, u1] = xarErlExprList(args, env, stbl, null);
        if ((avals === null)) {
          return ["{values}", u1];
        } else if ((tail(avals) === null)) {
          return [head(avals), u1];
        } else {
          return [("{values, " + stringJoin(avals, ", ") + "}"), u1];
        }
      })()
    ),
    (al_equal(hn, "error"))(
      (() => {
        const [avals, u1] = xarErlExprList(args, env, stbl, null);
        if ((avals === null)) {
          return ["error(alien_error)", u1];
        } else if ((tail(avals) === null)) {
          return [("error(" + head(avals) + ")"), u1];
        } else {
          return [("error({" + stringJoin(avals, ", ") + "})"), u1];
        }
      })()
    ),
    (al_equal(hn, "catch-return"))(
      (() => {
        const cbody = ((args === null) ? [null] : args);
        const [bstr, u1] = xarErlRenderBody(cbody, env, stbl, true, al_wrap((lvl + 1n)));
        const [rv, env1] = xarErlFreshTmp("AlRv", xarErlEnvWithUsed(env, u1));
        const pad = xarIndent(lvl);
        const cpad = xarIndent(al_wrap((lvl + 1n)));
        return [("try\n" + cpad + bstr + "\n" + pad + "catch\n" + cpad + "throw:{al_return, " + rv + "} -> " + rv + "\n" + pad + "end"), xarErlEnvUsed(env1)];
      })()
    ),
    (al_equal(hn, "return-val"))(
      (() => {
        const [vstr, u1] = ((args === null) ? ["nil", u] : xarErlExpr(head(args), env, stbl, null, 0n));
        return [("throw({al_return, " + vstr + "})"), u1];
      })()
    ),
    (al_equal(hn, "future") && al_bool((n >= 1n)))(
      (() => {
        const [bstr, u1] = xarErlRenderBody(args, env, stbl, true, al_wrap((lvl + 1n)));
        return [("al_future(fun() -> " + bstr + " end)"), u1];
      })()
    ),
    "al_force"(1n, "force"),
    (al_equal(hn, "futurep") && al_bool((n === 1n)))(
      (() => {
        const [xs, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
        if (al_truthy(xarAtomExprP(head(args)))) {
          return [("(is_tuple(" + xs + ") andalso element(1, " + xs + ") =:= al_future)"), u1];
        } else {
          return [("al_futurep(" + xs + ")"), u1];
        }
      })()
    ),
    "al_try"(1n, "xa-try"),
    (al_equal(hn, "setq") && (al_bool((n === 2n)) && symbolp(head(args))))(
      (() => {
        const katom = xarErlAtomLit(al_str(head(args)), kw);
        const [vs, u1] = xarErlExpr(head(tail(args)), env, stbl, null, 0n);
        const [tv, env1] = xarErlFreshTmp("AlSet", xarErlEnvWithUsed(env, u1));
        return [("begin " + tv + " = " + vs + ", _ = put(" + katom + ", " + tv + "), " + tv + " end"), xarErlEnvUsed(env1)];
      })()
    ),
    (al_equal(hn, "while") && al_bool((n >= 1n)))(
      (() => {
        const [cs, u1] = xarErlCond(head(args), env, stbl);
        const [bs, u2] = xarErlRenderBody(((tail(args) === null) ? [null] : tail(args)), xarErlEnvWithUsed(env, u1), stbl, true, al_wrap((lvl + 1n)));
        return [("al_while(fun() -> " + cs + " end, fun() -> " + bs + " end)"), u2];
      })()
    ),
    (al_truthy(xarStrEq2(hn, "/", "fx/")) ? al_bool((n >= 2n)) : null)(
      (() => {
        const [avals, u1] = xarErlExprList(args, env, stbl, null);
        const res = xarRenderHelperFold("al_div", tail(avals), head(avals));
        return [(al_equal(hn, "fx/") ? ("al_wrap(" + res + ")") : res), u1];
      })()
    ),
    (al_truthy(xarStrEq2(hn, "mod", "fxmod")) ? al_bool((n >= 2n)) : null)(
      (() => {
        const [avals, u1] = xarErlExprList(args, env, stbl, null);
        return [xarRenderHelperFold("al_mod", tail(avals), head(avals)), u1];
      })()
    ),
    (al_bool((!(xarErlInfixOp(hn) === null))))(
      (() => {
        const op = xarErlInfixOp(hn);
        const wrap = xarFxWrapOpP(hn);
        if ((n === 0n)) {
          if ((al_equal(hn, "+") || al_equal(hn, "fx+") || al_equal(hn, "f64+"))) {
            return ["0", u];
          } else if ((al_equal(hn, "*") || al_equal(hn, "fx*") || al_equal(hn, "f64*"))) {
            return ["1", u];
          } else {
            return ["0", u];
          }
        } else if ((n === 1n)) {
          const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
          if ((al_equal(hn, "-") || al_equal(hn, "fx-") || al_equal(hn, "f64-"))) {
            const r = ("(-" + xarWrapRecv(a0) + ")");
            return [(al_truthy(wrap) ? ("al_wrap(" + r + ")") : r), u1];
          } else {
            return [a0, u1];
          }
        } else if ((al_truthy(xarStrEq2(hn, "fxshl", "fxshr")) && (n === 2n))) {
          const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
          const a1Ast = head(tail(args));
          const [a1, u2] = xarErlExpr(a1Ast, xarErlEnvWithUsed(env, u1), stbl, null, 0n);
          const rhs = ((numberp(a1Ast) && (a1Ast >= 0n) && (a1Ast <= 63n)) ? a1 : ("(" + a1 + " band 63)"));
          const r = ("(" + a0 + " " + op + " " + rhs + ")");
          return [(al_truthy(wrap) ? ("al_wrap(" + r + ")") : r), u2];
        } else {
          const [avals, u1] = xarErlExprList(args, env, stbl, null);
          const r = xarErlFoldBin(op, tail(avals), head(avals));
          return [(al_truthy(wrap) ? ("al_wrap(" + r + ")") : r), u1];
        }
      })()
    ),
    (al_bool((!(xarErlCmpOp(hn) === null))))(
      (() => {
        const op = xarErlCmpOp(hn);
        if ((n < 2n)) {
          return ["true", u];
        } else {
          const [avals, u1] = xarErlExprList(args, env, stbl, null);
          return [xarErlFoldCmp(op, avals, null), u1];
        }
      })()
    ),
    (al_equal(hn, "null") && al_bool((n === 1n)))(
      (() => {
        const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
        if (al_truthy(xarAtomExprP(head(args)))) {
          return [("(" + a0 + " =:= nil orelse " + a0 + " =:= [])"), u1];
        } else {
          return [("al_null(" + a0 + ")"), u1];
        }
      })()
    ),
    (al_equal(hn, "pairp") && al_bool((n === 1n)))(
      (() => {
        const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
        if (al_truthy(xarAtomExprP(head(args)))) {
          return [("(is_list(" + a0 + ") andalso " + a0 + " =/= [])"), u1];
        } else {
          return [("al_pairp(" + a0 + ")"), u1];
        }
      })()
    ),
    "is_number"(1n, "numberp"),
    "is_float"(1n, "f64p"),
    "is_atom"(1n, "symbolp"),
    "is_list"(1n, "stringp"),
    "is_map"(1n, "mapp"),
    "is_pid"(1n, "pidp"),
    "al_vecp"(1n, "pvecp"),
    (
      (
        al_equal(hn, "vecp") ||
        (
          al_equal(hn, "i64-vecp") ||
          (
            al_equal(hn, "f64-vecp") ||
            (al_equal(hn, "f32-vecp") || (al_equal(hn, "i32-vecp") || al_equal(hn, "u8-vecp")))
          )
        )
      ) &&
      al_bool((n === 1n))
    )(
      (() => {
        const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
        if (al_truthy(xarAtomExprP(head(args)))) {
          return [("(is_tuple(" + a0 + ") andalso element(1, " + a0 + ") =:= al_vec)"), u1];
        } else {
          return [("al_vecp(" + a0 + ")"), u1];
        }
      })()
    ),
    (al_equal(hn, "cons") && al_bool((n === 2n)))(
      (() => {
        const [h, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
        const tlAst = head(tail(args));
        if (((tlAst === null) ||
          (pairp(tlAst) &&
            symbolp(head(tlAst)) &&
            al_eq(head(tlAst), sym("quote")) &&
            (head(tail(tlAst)) === null)))) {
          return [("[" + h + "]"), u1];
        } else if ((pairp(tlAst) &&
          symbolp(head(tlAst)) &&
          al_truthy(xarStrEq2(al_str(head(tlAst)), "list", "cons")))) {
          const [tl, u2] = xarErlExpr(tlAst, xarErlEnvWithUsed(env, u1), stbl, null, 0n);
          return [("[" + h + " | " + tl + "]"), u2];
        } else {
          const [tl, u2] = xarErlExpr(tlAst, xarErlEnvWithUsed(env, u1), stbl, null, 0n);
          return [("al_cons(" + h + ", " + tl + ")"), u2];
        }
      })()
    ),
    "al_car"(1n, "car"),
    "al_cdr"(1n, "cdr"),
    "al_car(al_cdr("("))")(1n, "cadr"),
    "al_cdr(al_cdr("("))")(1n, "cddr"),
    (al_equal(hn, "list"))(
      (() => {
        const [avals, u1] = xarErlExprList(args, env, stbl, null);
        return [xarErlFmtDelim("[", "]", avals, lvl, 100n), u1];
      })()
    ),
    (al_equal(hn, "vec"))(
      (() => {
        const [avals, u1] = xarErlExprList(args, env, stbl, null);
        return [xarErlFmtDelim("al_vec([", "])", avals, lvl, 100n), u1];
      })()
    ),
    "al_nth"(2n, "nth"),
    "lists:reverse"(1n, "reverse"),
    (al_equal(hn, "append") && al_bool((n === 2n)))(
      (() => {
        const [a, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
        const [b, u2] = xarErlExpr(head(tail(args)), xarErlEnvWithUsed(env, u1), stbl, null, 0n);
        return [("(" + a + " ++ " + b + ")"), u2];
      })()
    ),
    (al_equal(hn, "make-map") && al_bool((n === 0n)))(["#{}", u]),
    (al_equal(hn, "map"))(
      (
        (args === null)
          ? ["#{}", u]
          : (() => {
            const [avals, u1] = xarErlExprList(args, env, stbl, null);
            return [("#{" + stringJoin(xarErlMapPairs(avals, null), ", ") + "}"), u1];
          })()
      )
    ),
    (al_truthy(xarStrEq2(hn, "map-get", "get")) ? al_bool((n === 2n)) : null)(
      (() => {
        const [m, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
        const [k, u2] = xarErlExpr(head(tail(args)), xarErlEnvWithUsed(env, u1), stbl, null, 0n);
        return [("maps:get(" + k + ", " + m + ", nil)"), u2];
      })()
    ),
    "al_map_get_or"(3n, "map-get-or", "get-or"),
    "al_vec_get_or"(3n, "vec-get-or", "pvec-get-or"),
    "al_list_head_or"(2n, "list-head-or"),
    "al_try_parse_lisp"(1n, "try-parse-lisp"),
    (al_truthy(xarStrEq2(hn, "map-has", "has")) ? al_bool((n === 2n)) : null)(
      (() => {
        const [m, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
        const [k, u2] = xarErlExpr(head(tail(args)), xarErlEnvWithUsed(env, u1), stbl, null, 0n);
        return [("maps:is_key(" + k + ", " + m + ")"), u2];
      })()
    ),
    (al_equal(hn, "map-put") && al_bool((n === 3n)))(
      (() => {
        const [avals, u1] = xarErlExprList(args, env, stbl, null);
        return [("maps:put(" + head(tail(avals)) + ", " + head(tail(tail(avals))) + ", " + head(avals) + ")"), u1];
      })()
    ),
    "al_put"(3n, "put"),
    (al_truthy(xarStrEq2(hn, "map-del", "del")) ? al_bool((n === 2n)) : null)(
      (() => {
        const [m, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
        const [k, u2] = xarErlExpr(head(tail(args)), xarErlEnvWithUsed(env, u1), stbl, null, 0n);
        return [("maps:remove(" + k + ", " + m + ")"), u2];
      })()
    ),
    "maps:keys"(1n, "map-keys"),
    (xarStrEq2(hn, "string-append", "cat"))(
      (() => {
        const [avals, u1] = xarErlExprList(args, env, stbl, null);
        if ((avals === null)) {
          return ["\"\"", u1];
        } else if ((tail(avals) === null)) {
          return [head(avals), u1];
        } else {
          return [("(" + stringJoin(avals, " ++ ") + ")"), u1];
        }
      })()
    ),
    "al_str"(1n, "str"),
    "al_int"(1n, "int"),
    (al_equal(hn, "f64") && al_bool((n === 1n)))(
      (() => {
        const a0Ast = head(args);
        if ((numberp(a0Ast) && (a0Ast >= -9223372036854775808n) && (a0Ast <= 9223372036854775807n))) {
          return [(al_str(a0Ast) + ".0"), u];
        } else {
          const [a0, u1] = xarErlExpr(a0Ast, env, stbl, null, 0n);
          return [("al_f64(" + a0 + ")"), u1];
        }
      })()
    ),
    "trunc"(1n, "f64->int"),
    "al_str"(1n, "f64->str"),
    "al_sym"(1n, "string-to-symbol", "sym"),
    "string:lowercase"(1n, "string-downcase"),
    "al_len"(
      1n,
      "string-length",
      "vec-len",
      "pvec-len",
      "map-len",
      "length",
      "slice-len",
      "i64-vec-len",
      "f64-vec-len",
      "f32-vec-len",
      "i32-vec-len",
      "u8-vec-len",
      "len"
    ),
    "al_at"(
      2n,
      "at",
      "vec-ref",
      "pvec-ref",
      "char-code-at",
      "byte",
      "i64-vec-ref",
      "f64-vec-ref",
      "f32-vec-ref",
      "i32-vec-ref",
      "u8-vec-ref"
    ),
    "al_sub"(3n, "sub", "slice", "substring"),
    "al_vec"(
      1n,
      "i64-vec-from-list",
      "f64-vec-from-list",
      "f32-vec-from-list",
      "i32-vec-from-list",
      "u8-vec-from-list"
    ),
    "al_vec(lists:duplicate("("))")(2n, "i64-vec-make", "f32-vec-make", "i32-vec-make", "u8-vec-make"),
    "al_vec_sum"(1n, "i64-vec-sum", "f64-vec-sum", "f32-vec-sum", "i32-vec-sum", "u8-vec-sum"),
    (xarAdtCtorHeadP(hn, env, stbl))(
      (() => {
        const [_ak, _bk, vmem, _tm] = xarResolveAdtVar(hn, env, stbl);
        const [avals, u1] = xarErlExprList(args, env, stbl, null);
        const tag = xarErlAdtTag(vmem, kw);
        if ((avals === null)) {
          return [("{" + tag + "}"), u1];
        } else {
          return [("{" + tag + ", " + stringJoin(avals, ", ") + "}"), u1];
        }
      })()
    ),
    t(
      (() => {
        const target = xarErlResolveCallTarget(hn, env, stbl);
        const vk = xarErlLookupVarMacro(hn, env, stbl);
        const [avals, u1] = xarErlExprList(args, env, stbl, null);
        const fvals = ((vk === null) ? avals : xarErlPackVarArgs(avals, vk, null));
        return [xarErlFmtDelim((target + "("), ")", fvals, lvl, 100n), u1];
      })()
    )
  );
}

/** Render `requires` or `ensures` contract predicates as indented `al_assert(..., kind)` Erlang expressions. */
export function xarErlRenderAsserts(exprs: unknown, kind: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((exprs === null)) {
    return [reverse(acc), xarErlEnvUsed(env)];
  } else {
    const [cs, u1] = xarErlCond(head(exprs), env, stbl);
    return xarErlRenderAsserts(tail(exprs), kind, xarErlEnvWithUsed(env, u1), stbl, cons(("    al_assert(" + cs + ", \"" + kind + "\")"), acc));
  }
}

/** Render termination `(decreases ...)` measures as indented `% decreases:` comments inside Erlang function bodies. */
export function xarErlRenderDecreases(decs: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((decs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const [es, _u] = xarErlExpr(head(decs), env, stbl, null, 0n);
    return xarErlRenderDecreases(tail(decs), env, stbl, cons(("    % decreases: " + xarSanitizeComment(es, null) + "\n"), acc));
  }
}

/** Format parameter type annotations into a comma-separated Erlang `-spec` argument list, defaulting untyped slots to `any()`. */
export function xarErlFmtSpecParams(ptypes: unknown, acc: unknown): unknown {
  if ((ptypes === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    return xarErlFmtSpecParams(tail(ptypes), cons(((head(ptypes) === null) ? "any()" : head(ptypes)), acc));
  }
}

/** Check whether at least one parameter carries a type annotation so `-spec` comments are emitted only when typed. */
export function xarErlHasAnyTypeP(ptypes: unknown): unknown {
  if ((ptypes === null)) {
    return null;
  } else if ((!(head(ptypes) === null))) {
    return true;
  } else {
    return xarErlHasAnyTypeP(tail(ptypes));
  }
}

/** Render a `def`/`defun`/`def-`/`defmacro` as an Erlang function clause with docblocks, `-spec` comments, contracts, and `Result` postcondition checks. */
export function xarErlRenderDefun(form: unknown, isLocal: unknown, isMacro: unknown, env0: unknown, stbl: unknown, doc: unknown, annotate: unknown): unknown {
  const [_fnSym, rawFn, tparams0] = xarSplitFnHdr(head(tail(form)));
  const [tparams, evars] = xarPartitionTparams(tparams0);
  const params = head(tail(tail(form)));
  const rest = tail(tail(tail(form)));
  const kw = xarErlEnvKw(env0);
  const cm = xarErlEnvCurmod(env0);
  const fnName = xarErlFlatFnName(rawFn, cm, kw, stbl);
  const modCtx = xarEnvToModCtx(xarEnvWithMod(xarEnvEmpty("py"), cm, xarErlEnvAliases(env0), xarErlEnvUnqual(env0)));
  const tpset = ((tparams === null) ? null : xarTparamStrsToSet(tparams, new Map()));
  const evset = ((evars === null) ? null : xarTparamStrsToSet(evars, new Map()));
  const stblTp = xarStblWithEvset(xarStblWithTpset(stbl, tpset), evset);
  const ann = (al_truthy(annotate) ? xarErlAnnotateLine(form) : "");
  const [hasRet, rawRet, hasCap, capSpec, reqs0, ens0, decs, body] = xarSplitDefunPartsEv(rest, evset);
  const [retTyExpr, hasRpred, rpred] = (
  al_truthy(hasRet)
    ? xarSplitRetRefinementTp(rawRet, stblTp, tpset, modCtx)
    : [null, null, null]
);
  const fnEnv0 = xarErlEnvMake(new Map(), new Map(), kw, cm, xarErlEnvAliases(env0), xarErlEnvUnqual(env0), xarErlEnvFuns(env0), xarErlEnvVars(env0));
  const [pnames, ptypes, paramReqs, uniqPs, env1] = xarErlBindParamsEx(params, isMacro, fnEnv0, stblTp, null, null, null, null);
  const reqs = xarAppendFast(paramReqs, reqs0);
  const ens = (al_truthy(hasRpred) ? cons(rpred, ens0) : ens0);
  const retTy = (al_truthy(hasRet) ? xarErlRenderType(retTyExpr, env1, stblTp, tpset) : null);
  const uniqAll = (
    (al_truthy(hasRet) && al_truthy(xarTyIsUniqueP(retTyExpr)))
      ? xarAppendFast(uniqPs, [("-> " + al_str(retTyExpr))])
      : uniqPs
  );
  const specCmt = (
    (al_truthy(hasRet) || al_truthy(xarErlHasAnyTypeP(ptypes)))
      ? ("% -spec " + fnName + "(" + xarErlFmtSpecParams(ptypes, null) + ") -> " + (al_truthy(hasRet) ? retTy : "any()") + ".\n")
      : ""
  );
  const bounds = xarTparamBounds(tparams, xarHdrConstraints(head(tail(form))), null);
  const benv = [new Map(), new Map(), kw, cm, xarErlEnvAliases(env0), xarErlEnvUnqual(env0)];
  const reqCmt = (
    al_truthy(xarAnyBoundsP(bounds))
      ? ("% requires: " + xarSanitizeComment(
        xarBoundsNoteIn(xarPascalTparams(tparams, kw, null), bounds, benv, stbl, kw, "py", null),
        null
      ) + "\n")
      : ""
  );
  const locCmt = (al_truthy(isMacro) ? "% @macro\n" : (al_truthy(isLocal) ? "% local\n" : ""));
  const capS = (al_truthy(hasCap) ? xarFmtCapSpec(capSpec) : ((!(evars === null)) ? stringJoin(evars, " ") : null));
  const capCmt = ((capS === null) ? "" : ("% !caps: " + xarSanitizeComment(capS, null) + "\n"));
  const uniqCmt = (
    (uniqAll === null)
      ? ""
      : ("% !unique: " + xarSanitizeComment(stringJoin(uniqAll, ", "), null) + "\n")
  );
  const decS = xarErlRenderDecreases(decs, env1, stblTp, null);
  const [reqLines, u1] = xarErlRenderAsserts(reqs, "requires", env1, stblTp, null);
  const env2 = xarErlEnvWithUsed(env1, u1);
  const reqPfx = ((reqLines === null) ? "" : (stringJoin(reqLines, ",\n") + ",\n"));
  if ((ens === null)) {
    const [bstr, _u2] = xarErlRenderBody(body, env2, stblTp, true, 1n);
    return (ann + doc + locCmt + capCmt + uniqCmt + reqCmt + specCmt + fnName + "(" + stringJoin(pnames, ", ") + ") ->\n" + decS + reqPfx + "    " + bstr + ".\n\n");
  } else {
    const [rvar, env3] = xarErlFreshTmp("Result", env2);
    const [bstr, u2] = xarErlRenderBody(body, env3, stblTp, null, 1n);
    const ensEnv = xarErlEnvMake(mapPut(xarErlEnvRmap(env3), "result", rvar), u2, kw, cm, xarErlEnvAliases(env3), xarErlEnvUnqual(env3), xarErlEnvFuns(env3), xarErlEnvVars(env3));
    const [ensLines, _u3] = xarErlRenderAsserts(ens, "ensures", ensEnv, stblTp, null);
    return (ann + doc + locCmt + capCmt + uniqCmt + reqCmt + specCmt + fnName + "(" + stringJoin(pnames, ", ") + ") ->\n" + decS + reqPfx + "    " + rvar + " = " + bstr + ",\n" + stringJoin(ensLines, ",\n") + ",\n" + "    " + rvar + ".\n\n");
  }
}

/**
 * Struct -> -record(name, {f1, f2}). + non-colliding make_/p/getter/with_ helpers
 * Collect `(raw-field-str . mangled-field-atom)` pairs so getters/updaters derive names from raw
 * Alien field spellings while record patterns match the mangled Erlang field atoms.
 */
export function xarErlStructFieldPairs(fields: unknown, kw: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    const [fsym, _ht, _ty] = xarSplitTypedItem(head(fields));
    const raw = al_str(fsym);
    return xarErlStructFieldPairs(tail(fields), kw, cons(cons(raw, xarErlAtomIdent(raw, kw)), acc));
  }
}

/** Extract the mangled Erlang field atom list from `(raw . atom)` struct field pairs. */
export function xarErlPairCdrs(ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    return xarErlPairCdrs(tail(ps), cons(tail(head(ps)), acc));
  }
}

/**
 * Build deduplicated Erlang constructor variable names and `field = Var` record initializer pairs from
 * a struct's field atoms so distinct fields like `a-1` and `a1` never collide in the head pattern.
 */
export function xarErlStructCtorArgs(fatoms: unknown, used: unknown, accV: unknown, accP: unknown): unknown {
  if ((fatoms === null)) {
    return [reverse(accV), reverse(accP)];
  } else {
    const fa = head(fatoms);
    const base = xarErlVarBase(fa);
    const vn = (used.has(base) ? xarErlFreshVarLoop(base, 1n, used) : base);
    return xarErlStructCtorArgs(tail(fatoms), mapPut(used, vn, true), cons(vn, accV), cons((fa + " = " + vn), accP));
  }
}

/**
 * Emit non-colliding per-field record getter and functional-update (`with_`) helper functions for an
 * Erlang `-record`, deriving function names from raw Alien field names and threading `seen`.
 */
export function xarErlStructFieldHelpers(rname: unknown, sraw: unknown, curmod: unknown, fentries: unknown, kw: unknown, stbl: unknown, seen: unknown, acc: unknown): unknown {
  if ((fentries === null)) {
    return [bytesConcat(reverse(acc)), seen];
  } else {
    const fraw = head(head(fentries));
    const fa = tail(head(fentries));
    const gfn = xarErlFlatFnName((sraw + "-" + fraw), curmod, kw, stbl);
    const wfn = xarErlFlatFnName((sraw + "-with-" + fraw), curmod, kw, stbl);
    const gkey = ("__def_" + gfn + "/1");
    const wkey = ("__def_" + wfn + "/2");
    const hasG = al_bool(seen.has(gkey));
    const gline = (al_truthy(hasG) ? "" : (gfn + "(#" + rname + "{" + fa + " = Val}) -> Val.\n"));
    const seen1 = (al_truthy(hasG) ? seen : mapPut(seen, gkey, true));
    const hasW = al_bool(seen1.has(wkey));
    const wline = (al_truthy(hasW) ? "" : (wfn + "(Rec, Val) -> Rec#" + rname + "{" + fa + " = Val}.\n"));
    const seen2 = (al_truthy(hasW) ? seen1 : mapPut(seen1, wkey, true));
    return xarErlStructFieldHelpers(rname, sraw, curmod, tail(fentries), kw, stbl, seen2, cons((gline + wline), acc));
  }
}

/**
 * Render `(struct ...)` / `(defstruct ...)` as an Erlang `-record(...)` declaration plus non-colliding
 * `make_*`, `*_p`, getter, and updater helpers (giving a field named `p` priority over `s_p/1` as in Alien).
 */
export function xarErlRenderStruct(form: unknown, env: unknown, stbl: unknown, doc: unknown, annotate: unknown): unknown {
  const [_ssym, snameRaw, tparams0] = xarSplitTypeHdr(head(tail(form)));
  const [tparams, _evs] = xarPartitionTparams(tparams0);
  const kw = xarErlEnvKw(env);
  const cm = xarErlEnvCurmod(env);
  const rname = xarErlFlatFnName(snameRaw, cm, kw, stbl);
  const modCtx = xarEnvToModCtx(xarEnvWithMod(xarEnvEmpty("py"), cm, xarErlEnvAliases(env), xarErlEnvUnqual(env)));
  const tpset = xarTparamStrsToSet(tparams, new Map());
  const stblTp = xarStblWithHdrParams(stbl, tpset, tparams0);
  const fields = xarStructFieldsCtx(form, stblTp, tpset, modCtx);
  const fentries = xarErlStructFieldPairs(fields, kw, null);
  const fatoms = xarErlPairCdrs(fentries, null);
  const ann = (al_truthy(annotate) ? xarErlAnnotateLine(form) : "");
  const recDecl = (ann + doc + "-record(" + rname + ", {" + stringJoin(fatoms, ", ") + "}).\n\n");
  const funs = xarErlEnvFuns(env);
  const nfields = xarProperListLen(fatoms);
  const mkFn = xarErlFlatFnName(("make-" + snameRaw), cm, kw, stbl);
  const pFn = xarErlFlatFnName((snameRaw + "-p"), cm, kw, stbl);
  const mkKey = ("__def_" + mkFn + "/" + al_str(nfields));
  const pKey = ("__def_" + pFn + "/1");
  const [vargs, fpairs] = xarErlStructCtorArgs(fatoms, new Map(), null, null);
  const hasMk = al_bool(funs.has(mkKey));
  const mkLine = (
    al_truthy(hasMk)
      ? ""
      : (mkFn + "(" + stringJoin(vargs, ", ") + ") -> #" + rname + "{" + stringJoin(fpairs, ", ") + "}.\n")
  );
  const seen1 = (al_truthy(hasMk) ? funs : mapPut(funs, mkKey, true));
  const [flines, seen2] = xarErlStructFieldHelpers(rname, snameRaw, cm, fentries, kw, stbl, seen1, null);
  const hasP = al_bool(seen2.has(pKey));
  const pLine = (al_truthy(hasP) ? "" : (pFn + "(X) -> is_record(X, " + rname + ").\n"));
  const seen3 = (al_truthy(hasP) ? seen2 : mapPut(seen2, pKey, true));
  const hblock = (mkLine + pLine + flines);
  return [recDecl, ((al_len(hblock) === 0n) ? "" : (hblock + "\n")), seen3];
}

/** Data ADT -> tagged tuple -type comment/spec */
export function xarErlDataVarType(v: unknown, env: unknown, stbl: unknown, tpset: unknown): unknown {
  const kw = xarErlEnvKw(env);
  if (symbolp(v)) {
    return ("{" + xarErlAdtTag(al_str(v), kw) + "}");
  } else {
    const vraw = al_str(head(v));
    const tag = xarErlAdtTag(vraw, kw);
    const ftys = xarErlDataFieldTypes(tail(v), env, stbl, tpset, null);
    if ((ftys === null)) {
      return ("{" + tag + "}");
    } else {
      return ("{" + tag + ", " + stringJoin(ftys, ", ") + "}");
    }
  }
}

/** Render the field types of an ADT variant into Erlang Dialyzer type strings, defaulting untyped fields to `any()`. */
export function xarErlDataFieldTypes(fields: unknown, env: unknown, stbl: unknown, tpset: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    const [_fsym, hasTy, ty] = xarSplitTypedItem(head(fields));
    return xarErlDataFieldTypes(tail(fields), env, stbl, tpset, cons((al_truthy(hasTy) ? xarErlRenderType(ty, env, stbl, tpset) : "any()"), acc));
  }
}

/** Render all variants of a `(data ...)` sum type into `{tag, ...}` Erlang tagged-tuple type expressions. */
export function xarErlDataVariantsTypes(vs: unknown, env: unknown, stbl: unknown, tpset: unknown, acc: unknown): unknown {
  if ((vs === null)) {
    return reverse(acc);
  } else {
    return xarErlDataVariantsTypes(tail(vs), env, stbl, tpset, cons(xarErlDataVarType(head(vs), env, stbl, tpset), acc));
  }
}

/** Convert generic type parameter names into Erlang capitalized type variables for `%% -type` comments. */
export function xarErlTparamsVars(tps: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return reverse(acc);
  } else {
    return xarErlTparamsVars(tail(tps), cons(xarErlTvarName(head(tps)), acc));
  }
}

/** Render an algebraic `(data ...)` type as a `%% -type name(Params) :: {tag, ...} | ...` tagged-tuple specification comment. */
export function xarErlRenderData(form: unknown, env: unknown, stbl: unknown, doc: unknown, annotate: unknown): unknown {
  const [_tsym, tnameRaw, tparams0] = xarSplitTypeHdr(head(tail(form)));
  const [tparams, _evs] = xarPartitionTparams(tparams0);
  const kw = xarErlEnvKw(env);
  const cm = xarErlEnvCurmod(env);
  const tatom = xarErlFlatFnName(tnameRaw, cm, kw, stbl);
  const tpset = xarTparamStrsToSet(tparams, new Map());
  const stblTp = xarStblWithHdrParams(stbl, tpset, tparams0);
  const tvars = xarErlTparamsVars(tparams, null);
  const vstrs = xarErlDataVariantsTypes(tail(tail(form)), env, stblTp, tpset, null);
  const ann = (al_truthy(annotate) ? xarErlAnnotateLine(form) : "");
  const rhs = ((vstrs === null) ? "none()" : stringJoin(vstrs, " | "));
  return (ann + doc + "%% -type " + tatom + "(" + stringJoin(tvars, ", ") + ") :: " + rhs + ".\n\n");
}

/** Recognize Alien primitive/container names that translate directly to built-in Erlang Dialyzer types. */
export function xarErlPrimTypeP(nm: unknown): unknown {
  return (
    al_equal(nm, "i64") ||
    (
      al_equal(nm, "int") ||
      (
        al_equal(nm, "fixnum") ||
        (
          al_equal(nm, "num") ||
          (
            al_equal(nm, "f64") ||
            (
              al_equal(nm, "float") ||
              (
                al_equal(nm, "bool") ||
                (
                  al_equal(nm, "boolean") ||
                  (
                    al_equal(nm, "str") ||
                    (
                      al_equal(nm, "string") ||
                      (
                        al_equal(nm, "slice") ||
                        (
                          al_equal(nm, "sym") ||
                          (
                            al_equal(nm, "symbol") ||
                            (
                              al_equal(nm, "pid") ||
                              (
                                al_equal(nm, "any") ||
                                (
                                  al_equal(nm, "val") ||
                                  (
                                    al_equal(nm, "t") ||
                                    (
                                      al_equal(nm, "f64-vec") ||
                                      (
                                        al_equal(nm, "f32-vec") ||
                                        (
                                          al_equal(nm, "i64-vec") ||
                                          (
                                            al_equal(nm, "i32-vec") ||
                                            (
                                              al_equal(nm, "u8-vec") ||
                                              (
                                                al_equal(nm, "list") ||
                                                (
                                                  al_equal(nm, "vec") ||
                                                  (
                                                    al_equal(nm, "vector") ||
                                                    (
                                                      al_equal(nm, "pvec") ||
                                                      (
                                                        al_equal(nm, "map") ||
                                                        (al_equal(nm, "pair") || (al_equal(nm, "tuple") || al_equal(nm, "future")))
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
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

/** Return the set of built-in Erlang `name/arity` type keys that must not be redefined by user `-type` attributes. */
export function xarErlBuiltinTypeSet(): unknown {
  return xarListToSet(
    [
      "integer/0",
      "string/0",
      "list/0",
      "list/1",
      "map/0",
      "boolean/0",
      "term/0",
      "number/0",
      "node/0",
      "timeout/0",
      "byte/0",
      "char/0",
      "any/0",
      "none/0",
      "tuple/0",
      "atom/0",
      "float/0",
      "binary/0",
      "bitstring/0",
      "pid/0",
      "port/0",
      "reference/0",
      "function/0",
      "fun/0",
      "iolist/0",
      "iodata/0",
      "module/0",
      "mfa/0",
      "arity/0",
      "identifier/0",
      "no_return/0",
      "pos_integer/0",
      "neg_integer/0",
      "non_neg_integer/0",
      "nonempty_list/0",
      "nonempty_list/1",
      "maybe_improper_list/0",
      "maybe_improper_list/2",
      "nonempty_improper_list/2",
      "nonempty_maybe_improper_list/0",
      "nonempty_maybe_improper_list/2",
      "nonempty_string/0",
      "nonempty_binary/0",
      "nonempty_bitstring/0",
      "nil/0",
      "dynamic/0"
    ]
  );
}

/** Check whether a list of type parameter names contains duplicate Erlang variable spellings. */
export function xarErlTparamsDupP(tps: unknown, seen: unknown): unknown {
  if ((tps === null)) {
    return null;
  } else {
    const v = xarErlTvarName(head(tps));
    if (seen.has(v)) {
      return true;
    } else {
      return xarErlTparamsDupP(tail(tps), mapPut(seen, v, true));
    }
  }
}

/** Check whether a lowercased type parameter occurs anywhere inside a proper list of Alien type expressions. */
export function xarErlTvarUsedListP(tp: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (pairp(xs)) {
    if (al_truthy(xarErlTvarUsedP(tp, head(xs)))) {
      return true;
    } else {
      return xarErlTvarUsedListP(tp, tail(xs));
    }
  } else {
    return null;
  }
}

/** Check whether a lowercased type parameter is actually emitted by `xar-erl-render-type` for `ty`, matching its exact arity rules so unused Erlang `-type` params get `_`-prefixed. */
export function xarErlTvarUsedP(tp: unknown, ty: unknown): unknown {
  if (symbolp(ty)) {
    const [_isb, nm] = xarStripBang(stringDowncase(al_str(ty)));
    return al_equal(nm, tp);
  } else if ((pairp(ty) && symbolp(head(ty)))) {
    const [_isb, hn] = xarStripBang(stringDowncase(al_str(head(ty))));
    const args = tail(ty);
    if ((al_equal(hn, "list") || al_equal(hn, "vec") || al_equal(hn, "pvec") || al_equal(hn, "?"))) {
      return (pairp(args) ? xarErlTvarUsedP(tp, head(args)) : null);
    } else if (al_truthy(xarStrEq2(hn, "map", "pair"))) {
      return al_or(
        (pairp(args) ? xarErlTvarUsedP(tp, head(args)) : null),
        () => (pairp(args) ? (pairp(tail(args)) ? xarErlTvarUsedP(tp, head(tail(args))) : null) : null)
      );
    } else if (al_truthy(xarStrEq2(hn, "values", "tuple"))) {
      return (al_truthy(xarProperListP(args)) ? xarErlTvarUsedListP(tp, args) : null);
    } else if (al_equal(hn, "future")) {
      return null;
    } else if (al_truthy(xarStrEq2(hn, "fn", "function"))) {
      return al_or(
        (
          pairp(args)
            ? (al_truthy(xarProperListP(head(args))) ? xarErlTvarUsedListP(tp, head(args)) : null)
            : null
        ),
        () => (pairp(args) ? (pairp(tail(args)) ? xarErlTvarUsedP(tp, head(tail(args))) : null) : null)
      );
    } else if (al_equal(hn, "struct")) {
      return (pairp(args) ? ((tail(args) === null) ? xarErlTvarUsedP(tp, head(args)) : null) : null);
    } else if (al_equal(hn, "or")) {
      return (al_truthy(xarProperListP(args)) ? xarErlTvarUsedListP(tp, args) : null);
    } else if (al_equal(hn, "pid")) {
      return null;
    } else {
      return (al_truthy(xarProperListP(args)) ? xarErlTvarUsedListP(tp, args) : null);
    }
  } else {
    return null;
  }
}

/** Format generic type parameters for an Erlang `-type` header, mapping bare `_` to `_V` and prefixing `_` on parameters unused in the RHS so `erlc` accepts them. */
export function xarErlAliasTparamsVars(tps: unknown, ty: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return reverse(acc);
  } else {
    const tp = head(tps);
    const v0 = xarErlTvarName(tp);
    const v = (
      (al_truthy(xarErlTvarUsedP(tp, ty)) || ((al_len(v0) > 0n) && (al_at(v0, 0n) === 95n)))
        ? v0
        : ("_" + v0)
    );
    return xarErlAliasTparamsVars(tail(tps), ty, cons(v, acc));
  }
}

/** Validate that every type expression in a list is safe to emit inside a real Erlang `-type` attribute. */
export function xarErlTypeSafeListP(xs: unknown, env: unknown, stbl: unknown, tpset: unknown, safeSet: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    if (al_truthy(xarErlTypeSafeP(head(xs), env, stbl, tpset, safeSet))) {
      return xarErlTypeSafeListP(tail(xs), env, stbl, tpset, safeSet);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Check whether an Alien type expression references only built-in Erlang types, scoped type vars, and declared safe `-type` aliases. */
export function xarErlTypeSafeP(ty: unknown, env: unknown, stbl: unknown, tpset: unknown, safeSet: unknown): unknown {
  if (symbolp(ty)) {
    const [isb, nm] = xarStripBang(stringDowncase(al_str(ty)));
    const rawSym = (al_truthy(isb) ? al_sub(al_str(ty), 1n, al_len(al_str(ty))) : al_str(ty));
    if (((!(tpset === null)) && tpset.has(nm))) {
      return true;
    } else if (al_truthy(xarErlPrimTypeP(nm))) {
      return true;
    } else {
      const [tatom, isRem] = xarErlResolveTypeAtom(rawSym, env, stbl);
      return (al_bool((!al_truthy(isRem))) && al_bool(safeSet.has((tatom + "/0"))));
    }
  } else if ((pairp(ty) && symbolp(head(ty)))) {
    const [isb, hn] = xarStripBang(stringDowncase(al_str(head(ty))));
    const args = tail(ty);
    const rawHd = (al_truthy(isb) ? al_sub(al_str(head(ty)), 1n, al_len(al_str(head(ty)))) : al_str(head(ty)));
    if ((al_equal(hn, "list") || al_equal(hn, "vec") || al_equal(hn, "pvec") || al_equal(hn, "?"))) {
      if (pairp(args)) {
        return xarErlTypeSafeP(head(args), env, stbl, tpset, safeSet);
      } else {
        return true;
      }
    } else if (al_truthy(xarStrEq2(hn, "map", "pair"))) {
      return (
        al_truthy((pairp(args) ? xarErlTypeSafeP(head(args), env, stbl, tpset, safeSet) : true))
          ? (
            (pairp(args) && pairp(tail(args)))
              ? xarErlTypeSafeP(head(tail(args)), env, stbl, tpset, safeSet)
              : true
          )
          : null
      );
    } else if (al_truthy(xarStrEq2(hn, "values", "tuple"))) {
      return (al_truthy(xarProperListP(args)) ? xarErlTypeSafeListP(args, env, stbl, tpset, safeSet) : null);
    } else if (al_equal(hn, "future")) {
      return true;
    } else if (al_truthy(xarStrEq2(hn, "fn", "function"))) {
      return (
        al_truthy((
          (pairp(args) && al_truthy(xarProperListP(head(args))))
            ? xarErlTypeSafeListP(head(args), env, stbl, tpset, safeSet)
            : true
        ))
          ? (
            (pairp(args) && pairp(tail(args)))
              ? xarErlTypeSafeP(head(tail(args)), env, stbl, tpset, safeSet)
              : true
          )
          : null
      );
    } else if (al_equal(hn, "struct")) {
      if ((pairp(args) && (tail(args) === null))) {
        return xarErlTypeSafeP(head(args), env, stbl, tpset, safeSet);
      } else {
        return true;
      }
    } else if (al_equal(hn, "or")) {
      return (al_truthy(xarProperListP(args)) ? xarErlTypeSafeListP(args, env, stbl, tpset, safeSet) : null);
    } else if (al_equal(hn, "pid")) {
      return true;
    } else if (al_truthy(xarPrimVecHeadP(hn))) {
      return al_bool((xarPrimVecLen(args) >= 0n));
    } else {
      const [tatom, isRem] = xarErlResolveTypeAtom(rawHd, env, stbl);
      const vargs = xarStripEffTypeArgs(args, stringDowncase(al_str(head(ty))), stbl, xarEnvToModCtx(env));
      const n = xarProperListLen(vargs);
      return (
        (!al_truthy(isRem))
          ? (
            (n >= 0n)
              ? (
                safeSet.has((tatom + "/" + al_str(n)))
                  ? xarErlTypeSafeListP(vargs, env, stbl, tpset, safeSet)
                  : null
              )
              : null
          )
          : null
      );
    }
  } else {
    return true;
  }
}

/** Collect all `(type ...)` alias declarations across top-level and module forms, skipping duplicates and built-in Erlang type keys. */
export function xarErlCollectTypeAliasesLoop(forms: unknown, env: unknown, stbl: unknown, posPfx: unknown, idx: unknown, builtins: unknown, seen: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return [reverse(acc), seen];
  } else {
    const f = head(forms);
    const rem = tail(forms);
    const nidx = al_wrap((idx + 1n));
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarErlCollectTypeAliasesLoop(rem, env, stbl, posPfx, nidx, builtins, seen, acc);
    } else {
      const hn = al_str(head(f));
      const flen = xarProperListLen(f);
      if (al_equal(hn, "import")) {
        return xarErlCollectTypeAliasesLoop(rem, xarErlEnvApplyImport(env, f, stbl), stbl, posPfx, nidx, builtins, seen, acc);
      } else if ((al_equal(hn, "module") && (flen >= 2n) && symbolp(head(tail(f))))) {
        const mlow = stringDowncase(al_str(head(tail(f))));
        const cpfx = (al_equal(posPfx, "t:") ? ("m:" + al_str(idx) + ":") : (posPfx + al_str(idx) + ":"));
        const menv = xarErlEnvWithMod(env, mlow, new Map(), new Map());
        const [subEntries, seen1] = xarErlCollectTypeAliasesLoop(tail(tail(f)), menv, stbl, cpfx, 0n, builtins, seen, null);
        return xarErlCollectTypeAliasesLoop(rem, env, stbl, posPfx, nidx, builtins, seen1, xarRevAppend(subEntries, acc));
      } else if ((al_equal(hn, "type") &&
        (flen >= 3n) &&
        (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
        const [_tsym, traw, tparams0] = xarSplitTypeHdr(head(tail(f)));
        const [tparams, _evs] = xarPartitionTparams(tparams0);
        const kw = xarErlEnvKw(env);
        const cm = xarErlEnvCurmod(env);
        const tatom = xarErlFlatFnName(traw, cm, kw, stbl);
        const arity = xarProperListLen(tparams);
        const taKey = (tatom + "/" + al_str(arity));
        const posKey = (posPfx + al_str(idx));
        const dupTp = xarErlTparamsDupP(tparams, new Map());
        if ((al_truthy(dupTp) || seen.has(taKey) || builtins.has(taKey))) {
          return xarErlCollectTypeAliasesLoop(rem, env, stbl, posPfx, nidx, builtins, seen, acc);
        } else {
          return xarErlCollectTypeAliasesLoop(rem, env, stbl, posPfx, nidx, builtins, mapPut(seen, taKey, true), cons([taKey, posKey, tparams, head(tail(tail(f))), env, tparams0], acc));
        }
      } else {
        return xarErlCollectTypeAliasesLoop(rem, env, stbl, posPfx, nidx, builtins, seen, acc);
      }
    }
  }
}

/** Run one filtering pass over collected Erlang type aliases, retaining only those whose RHS is `erlc`-safe under `safe-set`. */
export function xarErlFilterSafeOnce(entries: unknown, stbl: unknown, safeSet: unknown, nextSet: unknown, dropped: unknown): unknown {
  if ((entries === null)) {
    return [nextSet, dropped];
  } else {
    const e = head(entries);
    const taKey = al_at(e, 0n);
    const tparams = al_at(e, 2n);
    const target = al_at(e, 3n);
    const eenv = al_at(e, 4n);
    const tparams0 = ((al_len(e) > 5n) ? al_at(e, 5n) : tparams);
    if ((!safeSet.has(taKey))) {
      return xarErlFilterSafeOnce(tail(entries), stbl, safeSet, nextSet, dropped);
    } else {
      const tpset = ((tparams === null) ? null : xarTparamStrsToSet(tparams, new Map()));
      const stblTp = xarStblWithHdrParams(stbl, tpset, tparams0);
      if (al_truthy(xarErlTypeSafeP(target, eenv, stblTp, tpset, safeSet))) {
        return xarErlFilterSafeOnce(tail(entries), stbl, safeSet, mapPut(nextSet, taKey, true), dropped);
      } else {
        return xarErlFilterSafeOnce(tail(entries), stbl, safeSet, nextSet, true);
      }
    }
  }
}

/** Compute the greatest fixed point of mutually `erlc`-safe Erlang `-type` aliases. */
export function xarErlComputeSafeTypes(entries: unknown, stbl: unknown, safeSet: unknown): unknown {
  const [nextSet, dropped] = xarErlFilterSafeOnce(entries, stbl, safeSet, new Map(), null);
  if (al_truthy(dropped)) {
    return xarErlComputeSafeTypes(entries, stbl, nextSet);
  } else {
    return nextSet;
  }
}

/** Extract positional keys and ordered `atom/arity` export entries for all `erlc`-safe Erlang type aliases. */
export function xarErlFinalizeSafeTypes(entries: unknown, safeSet: unknown, safePos: unknown, expAcc: unknown): unknown {
  if ((entries === null)) {
    return [safePos, reverse(expAcc)];
  } else {
    const e = head(entries);
    const taKey = al_at(e, 0n);
    const posKey = al_at(e, 1n);
    if (safeSet.has(taKey)) {
      return xarErlFinalizeSafeTypes(tail(entries), safeSet, mapPut(safePos, posKey, true), cons(taKey, expAcc));
    } else {
      return xarErlFinalizeSafeTypes(tail(entries), safeSet, safePos, expAcc);
    }
  }
}

/** Render a `(type Alias Target)` or `(type (Alias tp1 ...) Target)` form as a real Erlang `-type` attribute when `erlc`-safe, or a `%% -type` comment otherwise. */
export function xarErlRenderTypeAlias(form: unknown, env: unknown, stbl: unknown, doc: unknown, annotate: unknown, posKey: unknown): unknown {
  const [_tsym, tnameRaw, tparams0] = xarSplitTypeHdr(head(tail(form)));
  const [tparams, _evs] = xarPartitionTparams(tparams0);
  const targetTy = head(tail(tail(form)));
  const kw = xarErlEnvKw(env);
  const cm = xarErlEnvCurmod(env);
  const tatom = xarErlFlatFnName(tnameRaw, cm, kw, stbl);
  const tpset = ((tparams === null) ? null : xarTparamStrsToSet(tparams, new Map()));
  const stblTp = xarStblWithHdrParams(stbl, tpset, tparams0);
  const tvars = xarErlAliasTparamsVars(tparams, targetTy, null);
  const rhs = xarErlRenderType(targetTy, env, stblTp, tpset);
  const ann = (al_truthy(annotate) ? xarErlAnnotateLine(form) : "");
  const spos = ((stbl === null) ? null : stbl.get("__erl_safe_pos"));
  const pfx = (((!(spos === null)) && spos.has(posKey)) ? "-type " : "%% -type ");
  return (ann + doc + pfx + tatom + "(" + stringJoin(tvars, ", ") + ") :: " + rhs + ".\n\n");
}

/** Apply (import ...) to Erlang env */
export function xarErlEnvApplyImport(env: unknown, f: unknown, stbl: unknown): unknown {
  if ((!(pairp(tail(f)) && symbolp(head(tail(f)))))) {
    return env;
  } else {
    const tm = stringDowncase(al_str(head(tail(f))));
    const [hasAl, alias, hasOn, onlys] = xarParseImportOpts(tail(tail(f)), null, null, null, null);
    const apfx = (al_truthy(hasAl) ? stringDowncase(al_str(alias)) : tm);
    const al1 = mapPut(xarErlEnvAliases(env), apfx, tm);
    const uq0 = xarErlEnvUnqual(env);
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
    return xarErlEnvWithMod(env, xarErlEnvCurmod(env), al1, uq1);
  }
}

/** Top-level walk collecting records, type specs, functions, and stray expressions with positional docblocks and recursive `pos-pfx` keys. */
export function xarErlRenderFormsLoop(forms: unknown, env: unknown, stbl: unknown, docs: unknown, docPfx: unknown, posPfx: unknown, idx: unknown, annotate: unknown, recAcc: unknown, typeAcc: unknown, fnAcc: unknown, topAcc: unknown): unknown {
  if ((forms === null)) {
    return [recAcc, typeAcc, fnAcc, topAcc];
  } else {
    const f = head(forms);
    const rem = tail(forms);
    const nidx = al_wrap((idx + 1n));
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, typeAcc, fnAcc, cons(f, topAcc));
    } else {
      const hn = al_str(head(f));
      const flen = xarProperListLen(f);
      const doc = xarRenderDocblockFor(f, docs, docPfx, idx, "erl");
      if (((flen >= 3n) &&
        (((al_equal(hn, "def") ||
              al_equal(hn, "defun") ||
              al_equal(hn, "def-") ||
              al_equal(hn, "defun-local")) &&
            al_truthy(xarFnHdrP(head(tail(f))))) ||
          (al_equal(hn, "defmacro") && symbolp(head(tail(f))))))) {
        const code = xarErlRenderDefun(f, xarStrEq2(hn, "def-", "defun-local"), al_equal(hn, "defmacro"), env, stbl, doc, annotate);
        return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, typeAcc, cons(code, fnAcc), topAcc);
      } else if ((al_truthy(xarStrEq2(hn, "struct", "defstruct")) &&
        (flen >= 2n) &&
        (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
        const [rdecl, hcode, funs2] = xarErlRenderStruct(f, env, stbl, doc, annotate);
        const env2 = xarErlEnvMake(xarErlEnvRmap(env), xarErlEnvUsed(env), xarErlEnvKw(env), xarErlEnvCurmod(env), xarErlEnvAliases(env), xarErlEnvUnqual(env), funs2, xarErlEnvVars(env));
        return xarErlRenderFormsLoop(rem, env2, stbl, docs, docPfx, posPfx, nidx, annotate, cons(rdecl, recAcc), typeAcc, ((al_len(hcode) === 0n) ? fnAcc : cons(hcode, fnAcc)), topAcc);
      } else if ((al_equal(hn, "data") &&
        (flen >= 2n) &&
        (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
        const tdecl = xarErlRenderData(f, env, stbl, doc, annotate);
        return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, cons(tdecl, typeAcc), fnAcc, topAcc);
      } else if ((al_equal(hn, "type") &&
        (flen >= 3n) &&
        (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
        const tdecl = xarErlRenderTypeAlias(f, env, stbl, doc, annotate, (posPfx + al_str(idx)));
        return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, cons(tdecl, typeAcc), fnAcc, topAcc);
      } else if ((al_equal(hn, "defvar") && (flen >= 2n) && symbolp(head(tail(f))))) {
        const raw = al_str(head(tail(f)));
        const kw = xarErlEnvKw(env);
        const cm = xarErlEnvCurmod(env);
        const vfn = xarErlFlatFnName(raw, cm, kw, stbl);
        const init = ((flen >= 3n) ? head(tail(tail(f))) : null);
        const ann = (al_truthy(annotate) ? xarErlAnnotateLine(f) : "");
        const [istr, _u] = xarErlExpr(init, env, stbl, true, 1n);
        const code = (ann + vfn + "() ->\n    " + istr + ".\n\n");
        return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, typeAcc, cons(code, fnAcc), topAcc);
      } else if (al_truthy(xarTraitFormP(f))) {
        const tdecl = xarErlRenderTrait(f, env, stbl, doc, annotate);
        return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, cons(tdecl, typeAcc), fnAcc, topAcc);
      } else if (al_truthy(xarImplFormP(f))) {
        const code = xarErlRenderImpl(f, env, stbl, doc, annotate);
        return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, typeAcc, cons(code, fnAcc), topAcc);
      } else if (al_equal(hn, "export")) {
        return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, typeAcc, fnAcc, topAcc);
      } else if (al_equal(hn, "extern-c")) {
        const code = (doc + xarRenderExternC(f, xarEnvEmptyS("erl", stbl), "erl"));
        return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, typeAcc, cons(code, fnAcc), topAcc);
      } else if (al_equal(hn, "export-c")) {
        const code = (doc + xarRenderExportC(f, xarEnvEmptyS("erl", stbl), "erl"));
        return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, typeAcc, cons(code, fnAcc), topAcc);
      } else if (al_equal(hn, "import")) {
        const env2 = xarErlEnvApplyImport(env, f, stbl);
        return xarErlRenderFormsLoop(rem, env2, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, typeAcc, fnAcc, topAcc);
      } else if ((al_equal(hn, "module") && (flen >= 2n) && symbolp(head(tail(f))))) {
        const mraw = al_str(head(tail(f)));
        const mlow = stringDowncase(mraw);
        const cpfx = (al_equal(docPfx, "t:") ? ("m:" + al_str(idx) + ":") : "");
        const pcpfx = (al_equal(posPfx, "t:") ? ("m:" + al_str(idx) + ":") : (posPfx + al_str(idx) + ":"));
        const mhdr = (doc + "% module " + xarSanitizeComment(mraw, null) + "\n\n");
        const menv = xarErlEnvWithMod(env, mlow, new Map(), new Map());
        const [r1, t1, f1, top1] = xarErlRenderFormsLoop(tail(tail(f)), menv, stbl, docs, cpfx, pcpfx, 0n, annotate, recAcc, typeAcc, cons(mhdr, fnAcc), topAcc);
        return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, r1, t1, f1, top1);
      } else {
        return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, typeAcc, fnAcc, cons(f, topAcc));
      }
    }
  }
}

/** Scan rendered Erlang code for referenced `al_*` helpers and close transitive helper dependencies (`al_assert` -> `al_truthy`, `al_f64` -> `al_int`). */
export function xarErlHelpersUsed(body: unknown): unknown {
  const u0 = xarListToSet(xarHelpersUsedLoop(xarErlHelperNames(), body, null));
  const u1 = (u0.has("al_assert") ? mapPut(u0, "al_truthy", true) : u0);
  const u2 = (u1.has("al_f64") ? mapPut(u1, "al_int", true) : u1);
  return u2;
}

/** Emit minimal Erlang definitions for only the `al_*` Alien semantics helper functions referenced in the rendered module. */
export function xarErlRenderHelpers(body: unknown): unknown {
  const used = xarErlHelpersUsed(body);
  if ((mapKeys(used) === null)) {
    return "";
  } else {
    return ("%% Alien semantics helpers\n\n" + xarCgeMPrelude(
      used,
      "al_truthy"(
        "al_truthy(nil) -> false;\n",
        "al_truthy(false) -> false;\n",
        "al_truthy(_) -> true.\n\n"
      ),
      "al_assert"(
        "al_assert(Cond, Kind) ->\n",
        "    case al_truthy(Cond) of\n",
        "        true -> ok;\n",
        "        false -> erlang:error({contract_failed, Kind})\n",
        "    end.\n\n"
      ),
      "al_div"(
        "al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->\n",
        "    Q = A div B,\n",
        "    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of\n",
        "        true -> Q - 1;\n",
        "        false -> Q\n",
        "    end;\n",
        "al_div(A, B) when is_float(A), is_float(B) ->\n",
        "    A / B.\n\n"
      ),
      "al_mod"(
        "al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->\n",
        "    M = A rem B,\n",
        "    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of\n",
        "        true -> M + B;\n",
        "        false -> M\n",
        "    end.\n\n"
      ),
      "al_wrap"(
        "al_wrap(X) when is_integer(X) ->\n",
        "    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).\n\n"
      ),
      "al_equal"("al_equal(A, B) -> A =:= B.\n\n"),
      "al_eq"("al_eq(A, B) -> A =:= B.\n\n"),
      "al_vec"("al_vec(Xs) -> {al_vec, Xs}.\n\n"),
      "al_at"(
        "al_at(nil, _) -> nil;\n",
        "al_at({al_vec, L}, I) ->\n",
        "    Len = length(L),\n",
        "    K = case I < 0 of true -> Len + I; false -> I end,\n",
        "    lists:nth(K + 1, L);\n",
        "al_at(L, I) when is_list(L) ->\n",
        "    Len = length(L),\n",
        "    K = case I < 0 of true -> Len + I; false -> I end,\n",
        "    lists:nth(K + 1, L).\n\n"
      ),
      "al_map_get_or"(
        "al_map_get_or(M, K, D) when is_map(M) ->\n",
        "    case maps:find(K, M) of\n",
        "        {ok, V} -> V;\n",
        "        error -> D\n",
        "    end;\n",
        "al_map_get_or(_, _, _) -> erlang:error(badarg).\n\n"
      ),
      "al_vec_get_or"(
        "al_vec_get_or({al_vec, L}, I, D) when is_integer(I) ->\n",
        "    Len = length(L),\n",
        "    K = case I < 0 of true -> Len + I; false -> I end,\n",
        "    case K >= 0 andalso K < Len of\n",
        "        true -> lists:nth(K + 1, L);\n",
        "        false -> D\n",
        "    end;\n",
        "al_vec_get_or(_, _, _) -> erlang:error(badarg).\n\n"
      ),
      "al_list_head_or"(
        "al_list_head_or(nil, D) -> D;\n",
        "al_list_head_or([], D) -> D;\n",
        "al_list_head_or([H | _], _) -> H;\n",
        "al_list_head_or(_, _) -> erlang:error(badarg).\n\n"
      ),
      "al_try_parse_lisp"(
        "al_try_parse_lisp(S) when is_list(S) -> alien_rt:try_parse_lisp(S);\n",
        "al_try_parse_lisp(_) -> erlang:error(badarg).\n\n"
      ),
      "al_put"(
        "al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);\n",
        "al_put({al_vec, L}, I, V) ->\n",
        "    Len = length(L),\n",
        "    K = case I < 0 of true -> Len + I; false -> I end,\n",
        "    {Prefix, [_ | Suffix]} = lists:split(K, L),\n",
        "    {al_vec, Prefix ++ [V | Suffix]}.\n\n"
      ),
      "al_len"(
        "al_len(nil) -> 0;\n",
        "al_len({al_vec, L}) -> length(L);\n",
        "al_len(M) when is_map(M) -> map_size(M);\n",
        "al_len(L) when is_list(L) -> length(L);\n",
        "al_len(B) when is_binary(B) -> byte_size(B).\n\n"
      ),
      "al_sub"(
        "al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};\n",
        "al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).\n\n"
      ),
      "al_nth"(
        "al_nth(I, L) when is_list(L), I >= 0 ->\n",
        "    case I < length(L) of\n",
        "        true -> lists:nth(I + 1, L);\n",
        "        false -> nil\n",
        "    end;\n",
        "al_nth(_, _) -> nil.\n\n"
      ),
      "al_cons"("al_cons(H, nil) -> [H];\n", "al_cons(H, T) -> [H | T].\n\n"),
      "al_car"("al_car([H | _]) -> H;\n", "al_car(_) -> nil.\n\n"),
      "al_cdr"("al_cdr([_ | T]) -> T;\n", "al_cdr(_) -> nil.\n\n"),
      "al_str"(
        "al_str(X) when is_integer(X) -> integer_to_list(X);\n",
        "al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);\n",
        "al_str(X) when is_atom(X) -> atom_to_list(X);\n",
        "al_str(X) when is_list(X) -> X;\n",
        "al_str(X) -> lists:flatten(io_lib:format(\"~p\", [X])).\n\n"
      ),
      "al_int"(
        "al_int(X) when is_integer(X) -> X;\n",
        "al_int(X) when is_float(X) -> trunc(X);\n",
        "al_int(S) when is_list(S) ->\n",
        "    case string:to_integer(string:trim(S, leading)) of\n",
        "        {N, _} when is_integer(N) -> N;\n",
        "        _ -> 0\n",
        "    end.\n\n"
      ),
      "al_f64"(
        "al_f64(X) when is_float(X) -> X;\n",
        "al_f64(X) when is_integer(X) ->\n",
        "    try float(X)\n",
        "    catch\n",
        "        error:badarg -> case X < 0 of true -> al_neg_inf; false -> al_inf end;\n",
        "        error:badarith -> case X < 0 of true -> al_neg_inf; false -> al_inf end\n",
        "    end;\n",
        "al_f64(S) when is_list(S) ->\n",
        "    case string:to_float(S) of\n",
        "        {F, _} when is_float(F) -> F;\n",
        "        _ -> al_f64(al_int(S))\n",
        "    end.\n\n"
      ),
      "al_sym"("al_sym(S) when is_list(S) -> list_to_atom(S);\n", "al_sym(A) when is_atom(A) -> A.\n\n"),
      "al_vec_sum"(
        "al_vec_sum({al_vec, L}) -> lists:sum(L);\n",
        "al_vec_sum(L) when is_list(L) -> lists:sum(L).\n\n"
      ),
      "al_apply"("al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).\n\n"),
      "al_future"(
        "al_future(Thunk) ->\n",
        "    Ref = make_ref(),\n",
        "    Parent = self(),\n",
        "    spawn(fun() -> Parent ! {Ref, Thunk()} end),\n",
        "    {al_future, Ref}.\n\n"
      ),
      "al_force"("al_force({al_future, Ref}) ->\n", "    receive {Ref, Val} -> Val end.\n\n"),
      "al_try"(
        "al_try(Thunk) ->\n",
        "    try {al_vec, [ok, Thunk()]}\n",
        "    catch _:Reason -> {al_vec, [err, Reason]}\n",
        "    end.\n\n"
      ),
      "al_while"(
        "al_while(Cond, Body) ->\n",
        "    case Cond() of\n",
        "        true -> Body(), al_while(Cond, Body);\n",
        "        false -> nil\n",
        "    end.\n\n"
      ),
      "al_pairp"("al_pairp([_ | _]) -> true;\n", "al_pairp(_) -> false.\n\n"),
      "al_null"("al_null(nil) -> true;\n", "al_null([]) -> true;\n", "al_null(_) -> false.\n\n"),
      "al_vecp"("al_vecp({al_vec, _}) -> true;\n", "al_vecp(_) -> false.\n\n"),
      "al_futurep"("al_futurep({al_future, _}) -> true;\n", "al_futurep(_) -> false.\n\n")
    ));
  }
}

/** Render the parameter types of a trait method header for an Erlang callback comment. */
export function xarErlTraitPtys(params: unknown, env: unknown, stbl: unknown, tpset: unknown, acc: XarStrlist): string {
  if ((!pairp(params))) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const [_ps, hasTy, ty] = xarSplitTypedItem(head(params));
    return xarErlTraitPtys(tail(params), env, stbl, tpset, cons((al_truthy(hasTy) ? xarErlRenderType(ty, env, stbl, tpset) : "any()"), acc));
  }
}

/** Emit one `-callback` comment per trait method, the Erlang reading of the contract each impl meets. */
export function xarErlTraitCallbacks(ms: unknown, env: unknown, stbl: unknown, kw: unknown, tpset: unknown, acc: XarStrlist): string {
  if ((ms === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const [mraw, params, hasRet, ret] = xarTraitMethodParts(head(ms));
    return xarErlTraitCallbacks(tail(ms), env, stbl, kw, tpset, cons(
      ("% -callback " + xarErlFlatFnName(mraw, xarErlEnvCurmod(env), kw, stbl) + "(" + xarErlTraitPtys(params, env, stbl, tpset, null) + ") -> " + (al_truthy(hasRet) ? xarErlRenderType(ret, env, stbl, tpset) : "any()") + ".\n"),
      acc
    ));
  }
}

/**
 * Render a Wave-T9C trait in Erlang: a commented callback block with supertrait and default notes,
 * since the dispatch itself is resolved before any Erlang code exists.
 */
export function xarErlRenderTrait(f: unknown, env: unknown, stbl: unknown, doc: unknown, annotate: unknown): unknown {
  const [traw, tyvar] = xarTraitHdr(f);
  const kw = xarErlEnvKw(env);
  const cm = xarErlEnvCurmod(env);
  const tkey = xarResolveTraitKeyRaw(traw, cm, xarErlEnvAliases(env), xarErlEnvUnqual(env), stbl);
  const tbase = al_map_get_or(stbl, ("__trait_pascal_" + tkey), xarKeyBase(tkey));
  const tname = (
    ((!(cm === null)) && (!(al_truthy(xarErlIsSingleModP(cm, stbl)))))
      ? (xarErlModAtom(cm, kw) + "__" + tbase)
      : tbase
  );
  const tpset = (al_equal(tyvar, "") ? null : xarTparamStrsToSet([tyvar], new Map()));
  const stblTp = xarStblWithTpset(stbl, tpset);
  const ann = (al_truthy(annotate) ? xarErlAnnotateLine(f) : "");
  return (doc + ann + "% " + xarSanitizeComment(xarTraitNote(tname), null) + "\n" + xarErlTraitSupersNote(f, tname, stbl) + xarErlTraitCallbacks(xarTraitMethods(f), env, stblTp, kw, tpset, null) + xarErlTraitDefaultsNote(f, kw, stbl) + "\n");
}

/** Comment recording a trait's supertraits: every impl of the trait also implements each of them. */
export function xarErlTraitSupersNote(f: unknown, tname: string, stbl: unknown): string {
  const sups = xarMapList(
    xarTraitSuperRaws(f),
    ((r) => {
      return al_map_get_or(stbl, ("__trait_pascal_" + stringDowncase(r)), r);
    })
  );
  if ((sups === null)) {
    return "";
  } else {
    return ("% Supertraits: " + stringJoin(sups, ", ") + " (every " + tname + " impl also implements each).\n");
  }
}

/**
 * Comment marking a trait's default methods as optional callbacks and naming the shared default
 * function an impl that omits one falls back to.
 */
export function xarErlTraitDefaultsNote(f: unknown, kw: unknown, stbl: unknown): string {
  const ds = xarTraitDefaults(f);
  if ((ds === null)) {
    return "";
  } else {
    const [traw, _tv] = xarTraitHdr(f);
    const tlow = stringDowncase(traw);
    const arity = ((d) => {
      return al_str(xarProperListLen(xarStripRestMarker(head(tail(tail(d))), null)));
    });
    const opts = xarMapList(
      ds,
      ((d) => {
        return (xarErlFlatFnName(al_str(head(tail(d))), null, kw, stbl) + "/" + arity(d));
      })
    );
    const dfl = xarMapList(
      ds,
      ((d) => {
        return (xarErlFlatFnName(al_str(xarTraitDefaultRef(f, stringDowncase(al_str(head(tail(d)))))), null, kw, stbl) + "/" + arity(d));
      })
    );
    return ("% -optional_callbacks([" + stringJoin(opts, ", ") + "]).\n" + "% Defaults: an impl omitting a method falls back to " + stringJoin(dfl, ", ") + ".\n");
  }
}

/**
 * Append an Erlang first-element guard on `{al_vec, L}` containers so `(vec i64 4)` and
 * `(f64-vec 4)` stay disjoint regardless of impl declaration order.
 */
export function xarErlVecElemGuard(base: string, vn: string, elem: string): string {
  if (al_equal(elem, "f64")) {
    return (base + ", (element(2, " + vn + ") =:= [] orelse is_float(hd(element(2, " + vn + "))))");
  } else if (al_equal(elem, "i64")) {
    return (base + ", (element(2, " + vn + ") =:= [] orelse is_integer(hd(element(2, " + vn + "))))");
  } else if (al_equal(elem, "bool")) {
    return (base + ", (element(2, " + vn + ") =:= [] orelse is_boolean(hd(element(2, " + vn + "))) orelse hd(element(2, " + vn + ")) =:= nil)");
  } else if (al_equal(elem, "str")) {
    return (base + ", (element(2, " + vn + ") =:= [] orelse is_list(hd(element(2, " + vn + "))))");
  } else {
    return base;
  }
}

/**
 * Resolve a concrete impl type head label (`point`, `color`, `m/color`) to its canonical struct or
 * ADT key in `stbl` using Erlang's module scope, aliases, and unqualified imports.
 */
export function xarErlImplResolveTkey(tlab: string, env: unknown, stbl: unknown): unknown {
  if (((stbl === null) || (al_len(tlab) === 0n))) {
    return null;
  } else {
    const n = al_len(tlab);
    const sl = xarLastSlashLoop(tlab, 0n, n, -1n);
    if (((sl > 0n) && (al_wrap((sl + 1n)) < n))) {
      const pfx = stringDowncase(al_sub(tlab, 0n, sl));
      const meml = stringDowncase(al_sub(tlab, al_wrap((sl + 1n)), n));
      const al = ((env === null) ? null : xarErlEnvAliases(env));
      const tm = ((al === null) ? pfx : al_map_get_or(al, pfx, pfx));
      const qk = (tm + "/" + meml);
      if ((stbl.has(("__is_struct_" + qk)) || stbl.has(("__adt_vraws_" + qk)))) {
        return qk;
      } else {
        return null;
      }
    } else {
      const cm = ((env === null) ? null : xarErlEnvCurmod(env));
      const uq = ((env === null) ? null : xarErlEnvUnqual(env));
      const tm = ((uq === null) ? null : uq.get(tlab));
      const ck = ((cm === null) ? null : (cm + "/" + tlab));
      const uk = ((tm === null) ? null : (tm + "/" + tlab));
      if (((!(ck === null)) && (stbl.has(("__is_struct_" + ck)) || stbl.has(("__adt_vraws_" + ck))))) {
        return ck;
      } else if (((!(uk === null)) && (stbl.has(("__is_struct_" + uk)) || stbl.has(("__adt_vraws_" + uk))))) {
        return uk;
      } else if ((stbl.has(("__is_struct_" + tlab)) || stbl.has(("__adt_vraws_" + tlab)))) {
        return tlab;
      } else {
        return null;
      }
    }
  }
}

/** Build `element(1, X) =:= <tag>` disjuncts for every variant of an Erlang ADT tuple guard. */
export function xarErlAdtTagChecks(vraws: unknown, vn: string, kw: unknown, acc: unknown): unknown {
  if ((!pairp(vraws))) {
    return reverse(acc);
  } else {
    const tag = xarErlAdtTag(head(vraws), kw);
    return xarErlAdtTagChecks(tail(vraws), vn, kw, cons(("element(1, " + vn + ") =:= " + tag), acc));
  }
}

/** Compute the Erlang record atom for a resolved struct key (`point` or `m/point`). */
export function xarErlStructKeyAtom(tkey: string, kw: unknown, stbl: unknown): string {
  const sl = xarLastSlashLoop(tkey, 0n, al_len(tkey), -1n);
  if (((sl > 0n) &&
    (al_wrap((sl + 1n)) < al_len(tkey)) &&
    al_truthy(xarModHasTypeP(al_sub(tkey, 0n, sl), al_sub(tkey, al_wrap((sl + 1n)), al_len(tkey)), stbl)))) {
    return xarErlFlatFnName(al_sub(tkey, al_wrap((sl + 1n)), al_len(tkey)), al_sub(tkey, 0n, sl), kw, stbl);
  } else {
    return xarErlFlatFnName(tkey, null, kw, stbl);
  }
}

/**
 * Erlang guard testing one impl's concrete type (including primitives, nil-inclusive booleans,
 * non-boolean symbols, structs, ADTs, `{al_vec, L}` vectors, and length-indexed vectors), or `""`
 * when the type has no cheap guard and becomes the catch-all.
 */
export function xarErlTypeGuard(ty: unknown, vn: string, env: unknown, stbl: unknown): string {
  const tlab = xarTyHeadLabel(ty);
  const vlen = xarTySizedLen(ty);
  const elem = xarTyElemHead(ty);
  const kw = ((env === null) ? null : xarErlEnvKw(env));
  const tkey = xarErlImplResolveTkey(tlab, env, stbl);
  const vraws = ((tkey === null) ? null : stbl.get(("__adt_vraws_" + tkey)));
  const isStruct_2 = (al_bool((!(tkey === null))) && al_bool(stbl.has(("__is_struct_" + tkey))));
  if (al_truthy(xarStrEq2(tlab, "i64", "int"))) {
    return ("is_integer(" + vn + ")");
  } else if (al_truthy(xarStrEq2(tlab, "num", "number"))) {
    return ("is_number(" + vn + ")");
  } else if (al_equal(tlab, "f64")) {
    return ("is_float(" + vn + ")");
  } else if (al_equal(tlab, "bool")) {
    return ("(is_boolean(" + vn + ") orelse " + vn + " =:= nil)");
  } else if ((al_equal(tlab, "f64-vec") || al_equal(tlab, "f32-vec"))) {
    const base = ("is_tuple(" + vn + "), tuple_size(" + vn + ") =:= 2, element(1, " + vn + ") =:= al_vec, is_list(element(2, " + vn + "))");
    const lchk = ((vlen >= 0n) ? (", length(element(2, " + vn + ")) =:= " + al_str(vlen)) : "");
    return xarErlVecElemGuard((base + lchk), vn, "f64");
  } else if ((al_equal(tlab, "i64-vec") || al_equal(tlab, "i32-vec") || al_equal(tlab, "u8-vec"))) {
    const base = ("is_tuple(" + vn + "), tuple_size(" + vn + ") =:= 2, element(1, " + vn + ") =:= al_vec, is_list(element(2, " + vn + "))");
    const lchk = ((vlen >= 0n) ? (", length(element(2, " + vn + ")) =:= " + al_str(vlen)) : "");
    return xarErlVecElemGuard((base + lchk), vn, "i64");
  } else if ((al_equal(tlab, "vec") || al_equal(tlab, "pvec"))) {
    const base = ("is_tuple(" + vn + "), tuple_size(" + vn + ") =:= 2, element(1, " + vn + ") =:= al_vec, is_list(element(2, " + vn + "))");
    const lchk = ((vlen >= 0n) ? (", length(element(2, " + vn + ")) =:= " + al_str(vlen)) : "");
    return xarErlVecElemGuard((base + lchk), vn, elem);
  } else if ((al_equal(tlab, "str") || al_equal(tlab, "list"))) {
    return ("is_list(" + vn + ")");
  } else if (al_equal(tlab, "sym")) {
    return ("is_atom(" + vn + ") andalso not is_boolean(" + vn + ") andalso " + vn + " =/= nil");
  } else if (al_equal(tlab, "map")) {
    return ("is_map(" + vn + ")");
  } else if (al_truthy(isStruct_2)) {
    const rname = xarErlStructKeyAtom(tkey, kw, stbl);
    return ("is_tuple(" + vn + "), tuple_size(" + vn + ") >= 1, element(1, " + vn + ") =:= " + rname);
  } else if ((!(vraws === null))) {
    const chks = xarErlAdtTagChecks(vraws, vn, kw, null);
    if ((chks === null)) {
      return "";
    } else if ((tail(chks) === null)) {
      return ("is_tuple(" + vn + "), tuple_size(" + vn + ") >= 1, " + head(chks));
    } else {
      return ("is_tuple(" + vn + "), tuple_size(" + vn + ") >= 1, (" + stringJoin(chks, " orelse ") + ")");
    }
  } else {
    return "";
  }
}

/**
 * Split Erlang impl records into those with a guard and those without, resolving each impl's target
 * type in its own module scope so the unguarded catch-all lands last.
 */
export function xarErlSplitGuarded(recs: unknown, vn: string, env: unknown, stbl: unknown, accG: unknown, accU: unknown): unknown {
  if ((recs === null)) {
    return [reverse(accG), reverse(accU)];
  } else {
    const rec = head(recs);
    const ienv = xarErlEnvWithMod(env, xarImplRecMod(rec), xarImplRecAl(rec), xarImplRecUq(rec));
    const [_tr, ty] = xarImplHdr(xarImplRecForm(rec));
    if ((al_len(xarErlTypeGuard(ty, vn, ienv, stbl)) === 0n)) {
      return xarErlSplitGuarded(tail(recs), vn, env, stbl, accG, cons(rec, accU));
    } else {
      return xarErlSplitGuarded(tail(recs), vn, env, stbl, cons(rec, accG), accU);
    }
  }
}

/**
 * Order Erlang dispatch impl records: every guarded clause first (a `num` impl after the `int`/`i64`/`f64`
 * impls it subsumes), then the single catch-all clause.
 */
export function xarErlOrderImpls(recs: unknown, vn: string, env: unknown, stbl: unknown): unknown {
  const [g, u] = xarErlSplitGuarded(recs, vn, env, stbl, null, null);
  const g2 = xarNumImplsLast(
    g,
    ((r) => {
      const [_tr, ty] = xarImplHdr(xarImplRecForm(r));
      return xarTyHeadLabel(ty);
    })
  );
  if ((u === null)) {
    return g2;
  } else {
    return xarAppendFast(g2, [head(u)]);
  }
}

/** Erlang variable names of a parameter list, the arguments a dispatch clause threads through. */
export function xarErlParamVars(params: unknown, acc: XarStrlist): XarStrlist {
  if ((!pairp(params))) {
    return reverse(acc);
  } else {
    const [psym, _ht, _ty] = xarSplitTypedItem(head(params));
    return xarErlParamVars(tail(params), cons(xarErlVarBase(al_str(psym)), acc));
  }
}

/**
 * Emit the guarded clauses of an Erlang trait-method dispatcher, resolving each impl record's guard
 * and helper function in that impl's own module scope.
 */
export function xarErlDispatchClauses(nm: string, tkey: string, mlow: string, recs: unknown, vars: XarStrlist, vn: string, env: unknown, kw: unknown, stbl: unknown, acc: XarStrlist): string {
  if ((recs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const rec = head(recs);
    const f = xarImplRecForm(rec);
    const imod = xarImplRecMod(rec);
    const ienv = xarErlEnvWithMod(env, imod, xarImplRecAl(rec), xarImplRecUq(rec));
    const [_traw, ty] = xarImplHdr(f);
    const last = al_bool((tail(recs) === null));
    const g = (al_truthy(last) ? "" : xarErlTypeGuard(ty, vn, ienv, stbl));
    const call = (xarErlFlatFnName((xarImplBaseRawIn(tkey, imod, ty) + "-" + mlow), imod, kw, stbl) + "(" + stringJoin(vars, ", ") + ")");
    const head_2 = (nm + "(" + stringJoin(vars, ", ") + ")" + ((al_len(g) === 0n) ? "" : (" when " + g)) + " ->\n    " + call + (al_truthy(last) ? ".\n\n" : ";\n"));
    return xarErlDispatchClauses(nm, tkey, mlow, tail(recs), vars, vn, env, kw, stbl, cons(head_2, acc));
  }
}

/** Render the Erlang dispatchers of a trait's multi-impl methods under the trait's declaring module. */
export function xarErlTraitDispatchers(mlows: unknown, tkey: string, recs: unknown, env: unknown, stbl: unknown, acc: XarStrlist): string {
  if ((mlows === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const mlow = head(mlows);
    const tmod = xarKeyMod(tkey);
    const kw = xarErlEnvKw(env);
    const defs = xarFilter(
      recs,
      ((r) => {
        return xarImplHasMemberP(xarImplRecForm(r), mlow);
      })
    );
    return xarErlTraitDispatchers(tail(mlows), tkey, recs, env, stbl, (
      ((defs === null) ||
        (tail(defs) === null) ||
        (!(al_truthy(xarTraitOwnsMethodP(tkey, mlow, stbl)))))
        ? acc
        : (() => {
          const d = head(xarFilter(
            xarImplMembers(xarImplRecForm(head(defs))),
            ((m) => {
              return al_equal(stringDowncase(xarImplMemberName(m)), mlow);
            })
          ));
          const [params, _hr, _rt] = xarDefSigParts(d);
          const vars = xarErlParamVars(params, null);
          const didx = xarTraitDispatchIdx(mlow, xarTraitFormOf(tkey, stbl));
          const vn = (((didx < 0n) || (didx >= xarProperListLen(vars))) ? "" : nth(didx, vars));
          const ordered = (al_equal(vn, "") ? [head(defs)] : xarErlOrderImpls(defs, vn, env, stbl));
          return cons(
            ("% " + xarSanitizeComment(
              ("Alien resolves trait method " + mlow + " statically; this view dispatches on the implementing argument."),
              null
            ) + "\n" + xarErlDispatchClauses(xarErlFlatFnName(mlow, tmod, kw, stbl), tkey, mlow, ordered, vars, (al_equal(vn, "") ? ((vars === null) ? "X" : head(vars)) : vn), env, kw, stbl, null)),
            acc
          );
        })()
    ));
  }
}

/** Render every definition one impl expands to with the ordinary Erlang function renderer. */
export function xarErlRenderImplDefs(ds: unknown, env: unknown, stbl: unknown, annotate: unknown, acc: XarStrlist): string {
  if ((ds === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xarErlRenderImplDefs(tail(ds), env, stbl, annotate, cons(
      xarErlRenderDefun(head(ds), null, null, env, stbl, "", (al_truthy(annotate) ? al_bool((!(al_truthy(xarErlStubDefP(head(ds), stbl))))) : null)),
      acc
    ));
  }
}

/**
 * True when an expanded impl member is a synthesized default stub (named after one of its impl's
 * inherited defaults), which `--annotate` must not present as user source.
 */
export function xarErlStubDefP(d: unknown, stbl: unknown): boolean {
  const nm = stringDowncase(xarImplMemberName(d));
  return al_map_get_or(((stbl === null) ? new Map() : stbl), ("__stub_def_" + nm), null);
}

/**
 * Render a Wave-T9C impl in Erlang: the per-impl functions in their own module plus, at the trait's
 * last impl, the monomorphic forwarders under the trait's declaring module.
 */
export function xarErlRenderImpl(f: unknown, env: unknown, stbl: unknown, doc: unknown, annotate: unknown): unknown {
  const [traw, ty] = xarImplHdr(f);
  const cm = xarErlEnvCurmod(env);
  const kw = xarErlEnvKw(env);
  const tkey = xarResolveTraitKeyRaw(traw, cm, xarErlEnvAliases(env), xarErlEnvUnqual(env), stbl);
  const tmod = xarKeyMod(tkey);
  const tbase = al_map_get_or(stbl, ("__trait_pascal_" + tkey), xarKeyBase(tkey));
  const tname = (
    ((!(tmod === null)) && (!(al_truthy(xarErlIsSingleModP(tmod, stbl)))))
      ? (xarErlModAtom(tmod, kw) + "__" + tbase)
      : tbase
  );
  const recs = xarTraitImplRecs(tkey, stbl);
  const impls = xarTraitImpls(tkey, stbl);
  const isLast = xarImplIsLastRecP(f, cm, recs);
  const ann = (al_truthy(annotate) ? xarErlAnnotateLine(f) : "");
  const mems = xarImplRenamedMembersIn(f, tkey, cm);
  const fwds = (al_truthy(isLast) ? xarTraitForwarderDefs(tkey, stbl) : null);
  const fwdEnv = xarErlEnvWithMod(env, tmod, xarErlEnvAliases(env), xarErlEnvUnqual(env));
  const disp = (
    al_truthy(isLast)
      ? xarErlTraitDispatchers(xarTraitMethodLows(xarTraitFormOf(tkey, stbl), impls), tkey, recs, env, stbl, null)
      : ""
  );
  return (doc + ann + "% " + xarSanitizeComment(("Alien impl (" + tname + " " + xarTyExprLabel(ty) + ")"), null) + "\n" + xarErlRenderImplDefs(mems, env, stbl, annotate, null) + xarErlRenderImplDefs(fwds, fwdEnv, stbl, annotate, null) + disp);
}

/**
 * Full Erlang rendering pipeline combining the Wave-T11 preparation, prescan, injective mangling,
 * single-module naming, records, functions, `al_toplevel/0`, and selective (and checked `num`) helpers.
 */
export function xarRenderErlProgramDocs(forms0: unknown, annotate: unknown, cases: unknown, docs: unknown): unknown {
  const r = (() => {
    const [forms, info] = xarT11Prepare(forms0, "erl");
    const stats = xarPrescanWithCases(forms, cases);
    const df = al_at(stats, 0n);
    const st = al_at(stats, 1n);
    const ef = al_at(stats, 2n);
    const kw = xarErlBuildMangle(forms, al_at(stats, 7n));
    const smod = xarErlSingleMod(forms);
    const stbl0 = mapPut(al_at(stats, 7n), "__kw_erl", kw);
    const stbl = ((smod === null) ? stbl0 : mapPut(stbl0, "__erl_single_mod", smod));
    const modName = ((smod === null) ? "alien_mod" : xarErlModAtom(smod, kw));
    const eff = xarFormatEffects(stats);
    const banner = ("% [Alien pure view (erlang) | " + al_str(df) + " fns, " + al_str(st) + " structs | " + al_str(ef) + " effectful]\n" + ((eff === null) ? "" : ("% effects: " + eff + "\n")));
    const [funs, vars, exps] = xarErlCollectFunsLoop(forms, null, xarModCtxEmpty(null), kw, stbl, new Map(), new Map(), null, new Map());
    const env0 = xarErlEnvMake(new Map(), new Map(), kw, null, new Map(), new Map(), funs, vars);
    const [taEntries, taSeen] = xarErlCollectTypeAliasesLoop(forms, env0, stbl, "t:", 0n, xarErlBuiltinTypeSet(), new Map(), null);
    const safeKeys = xarErlComputeSafeTypes(taEntries, stbl, taSeen);
    const [safePos, expTypes] = xarErlFinalizeSafeTypes(taEntries, safeKeys, new Map(), null);
    const stbl2 = mapPut(stbl, "__erl_safe_pos", safePos);
    const [recAcc, typeAcc, fnAcc, topAcc] = xarErlRenderFormsLoop(forms, env0, stbl2, docs, "t:", "t:", 0n, annotate, null, null, null, null);
    const topExprs = reverse(topAcc);
    const topFn = (
      (topExprs === null)
        ? ""
        : (() => {
          const [tb, _u] = xarErlRenderBody(topExprs, env0, stbl2, true, 1n);
          return ("al_toplevel() ->\n    " + tb + ".\n\n");
        })()
    );
    const expsAll = ((topExprs === null) ? exps : xarAppendFast(exps, ["al_toplevel/0"]));
    const expTypeLine = ((expTypes === null) ? "" : ("-export_type([" + stringJoin(expTypes, ", ") + "]).\n"));
    const modHdr = ("-module(" + modName + ").\n" + ((expsAll === null) ? "-export([]).\n" : ("-export([" + stringJoin(expsAll, ", ") + "]).\n")) + expTypeLine + "\n");
    const recStr = bytesConcat(reverse(recAcc));
    const typeStr = bytesConcat(reverse(typeAcc));
    const fnStr = (bytesConcat(reverse(fnAcc)) + topFn);
    const helperStr = (xarErlRenderHelpers(fnStr) + xarT11ErlNumHelpers(info));
    const out = xarGoFixUtf8((banner + modHdr + recStr + typeStr + fnStr + helperStr));
    return [out, df, st, ef, xarCountLines(out)];
  })();
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_at(r, 3n), al_at(r, 4n)];
}

/** Render parsed Alien forms to Erlang without raw-source docblocks. */
export function xarRenderErlProgram(forms: unknown, annotate: unknown, cases: unknown): unknown {
  return xarRenderErlProgramDocs(forms, annotate, cases, new Map());
}

