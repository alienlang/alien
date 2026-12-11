// [Alien pure view (js) | 205 fns, 0 structs | 68 effectful]
// effects: sys-exec=14, spawn=2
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

/** Fold an ASCII uppercase byte to lowercase during fast defmacro prescanning. */
/** @param {bigint} c @returns {bigint} */
function xalMacTolower(c) {
  if (((c >= 65n) && (c <= 90n))) {
    return al_wrap((c + 32n));
  } else {
    return c;
  }
}

/** Check whether a byte terminates a Lisp symbol token during defmacro prescanning. */
/** @param {bigint} c @returns {boolean} */
function xalMacDelimP(c) {
  return (
    al_bool((c <= 32n)) ||
    (
      al_bool((c === 40n)) ||
      (
        al_bool((c === 41n)) ||
        (
          al_bool((c === 59n)) ||
          (
            al_bool((c === 34n)) ||
            (al_bool((c === 39n)) || (al_bool((c === 44n)) || al_bool((c === 96n))))
          )
        )
      )
    )
  );
}

/** Skip from ';' to the end of the line during defmacro prescanning using vectorized byte search. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xalMacSkipCmt(s, i, n) {
  const nl = bytesFindByte(s, i, 10n);
  if ((nl < 0n)) {
    return n;
  } else {
    return nl;
  }
}

/** Skip a double-quoted string literal (respecting backslash escapes) during defmacro prescanning. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xalMacSkipStr(s, i, n) {
  if ((i >= n)) {
    return n;
  } else {
    const c = al_at(s, i);
    if ((c === 34n)) {
      return al_wrap((i + 1n));
    } else if (((c === 92n) && (al_wrap((i + 1n)) < n))) {
      return xalMacSkipStr(s, al_wrap((i + 2n)), n);
    } else {
      return xalMacSkipStr(s, al_wrap((i + 1n)), n);
    }
  }
}

/** Test whether index i begins a delimiter-terminated case-insensitive 'defmacro' keyword. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function xalMacMatchAtP(s, i, n) {
  return (
    (al_wrap((i + 8n)) <= n)
      ? (
        (xalMacTolower(al_at(s, i)) === 100n)
          ? (
            (xalMacTolower(al_at(s, al_wrap((i + 1n)))) === 101n)
              ? (
                (xalMacTolower(al_at(s, al_wrap((i + 2n)))) === 102n)
                  ? (
                    (xalMacTolower(al_at(s, al_wrap((i + 3n)))) === 109n)
                      ? (
                        (xalMacTolower(al_at(s, al_wrap((i + 4n)))) === 97n)
                          ? (
                            (xalMacTolower(al_at(s, al_wrap((i + 5n)))) === 99n)
                              ? (
                                (xalMacTolower(al_at(s, al_wrap((i + 6n)))) === 114n)
                                  ? (
                                    (xalMacTolower(al_at(s, al_wrap((i + 7n)))) === 111n)
                                      ? ((al_wrap((i + 8n)) === n) ? true : xalMacDelimP(al_at(s, al_wrap((i + 8n)))))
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

/** Decode a backslash escape inside a '|...|' escaped symbol during defmacro prescanning. */
/** @param {bigint} c @returns {bigint} */
function xalMacBarUnesc(c) {
  if ((c === 110n)) {
    return 10n;
  } else if ((c === 116n)) {
    return 9n;
  } else if ((c === 114n)) {
    return 13n;
  } else if ((c === 34n)) {
    return 34n;
  } else if ((c === 92n)) {
    return 92n;
  } else {
    return c;
  }
}

/** Return the expected lowercase ASCII byte at offset pos of 'defmacro'. */
/** @param {bigint} pos @returns {bigint} */
function xalMacDefmacroByte(pos) {
  if ((pos === 0n)) {
    return 100n;
  } else if ((pos === 1n)) {
    return 101n;
  } else if ((pos === 2n)) {
    return 102n;
  } else if ((pos === 3n)) {
    return 109n;
  } else if ((pos === 4n)) {
    return 97n;
  } else if ((pos === 5n)) {
    return 99n;
  } else if ((pos === 6n)) {
    return 114n;
  } else if ((pos === 7n)) {
    return 111n;
  } else {
    return -1n;
  }
}

/** Scan a '|...|' escaped symbol token to test whether its unescaped spelling is 'defmacro'. */
/** @param {string} s @param {bigint} idx @param {bigint} n @param {bigint} pos @param {boolean} ok @returns {[boolean, bigint]} */
function xalMacScanBar(s, idx, n, pos, ok) {
  if ((idx >= n)) {
    return cons(null, n);
  } else {
    const c = al_at(s, idx);
    if ((c === 124n)) {
      return cons((al_truthy(ok) ? al_bool((pos === 8n)) : null), al_wrap((idx + 1n)));
    } else if ((c === 92n)) {
      if ((al_wrap((idx + 1n)) >= n)) {
        return cons(null, n);
      } else {
        const uc = xalMacBarUnesc(al_at(s, al_wrap((idx + 1n))));
        const nok = (
          al_truthy(ok)
            ? (al_bool((pos < 8n)) && al_bool((xalMacTolower(uc) === xalMacDefmacroByte(pos))))
            : null
        );
        return xalMacScanBar(s, al_wrap((idx + 2n)), n, al_wrap((pos + 1n)), nok);
      }
    } else {
      const nok = (
        al_truthy(ok)
          ? (al_bool((pos < 8n)) && al_bool((xalMacTolower(c) === xalMacDefmacroByte(pos))))
          : null
      );
      return xalMacScanBar(s, al_wrap((idx + 1n)), n, al_wrap((pos + 1n)), nok);
    }
  }
}

/** Lexically scan source text (skipping comments and strings) for any plain or '|...|'-escaped defmacro. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {boolean} prevDelim @returns {boolean} */
function xalMayHaveDefmacroLoop(s, i, n, prevDelim) {
  if ((i >= n)) {
    return null;
  } else {
    const c = al_at(s, i);
    if ((c === 59n)) {
      return xalMayHaveDefmacroLoop(s, xalMacSkipCmt(s, al_wrap((i + 1n)), n), n, true);
    } else if ((c === 34n)) {
      return xalMayHaveDefmacroLoop(s, xalMacSkipStr(s, al_wrap((i + 1n)), n), n, true);
    } else if ((al_truthy(prevDelim) && (c === 124n))) {
      const res = xalMacScanBar(s, al_wrap((i + 1n)), n, 0n, true);
      if (al_truthy(head(res))) {
        return true;
      } else {
        return xalMayHaveDefmacroLoop(s, tail(res), n, true);
      }
    } else if (al_truthy(xalMacDelimP(c))) {
      return xalMayHaveDefmacroLoop(s, al_wrap((i + 1n)), n, true);
    } else if ((al_truthy(prevDelim) && al_truthy(xalMacMatchAtP(s, i, n)))) {
      return true;
    } else {
      return xalMayHaveDefmacroLoop(s, al_wrap((i + 1n)), n, null);
    }
  }
}

/**
 * Rule out ordinary macro-free units with native byte search before the exact lexical scan.
 * A vertical bar keeps the slow path: escapes can spell defmacro without that byte substring.
 */
// local
/** @param {(string | null)} s @returns {boolean} */
function xalMayHaveDefmacroP(s) {
  return (
    al_truthy(s)
      ? (
        ((bytesFindByte(s, 0n, 124n) >= 0n) || (stringFind(stringDowncase(s), "defmacro", 0n) >= 0n))
          ? (() => {
            const n = al_len(s);
            return xalMayHaveDefmacroLoop(s, xalSkipShebang(s, n), n, true);
          })()
          : null
      )
      : null
  );
}

/** Check all TOCTOU-verified manifest sources (reusing in-memory src-map when present) to see if any unit contains a defmacro. */
/** @caps (!fs-ro !try) */
function xalAnyHasDefmacroLoopWith(fstats, srcMap) {
  if ((fstats === null)) {
    return [null, null];
  } else {
    const fs = head(fstats);
    const idx = al_at(fs, 0n);
    const p = al_at(fs, 1n);
    const h16 = al_at(fs, 4n);
    const cached = (al_truthy(srcMap) ? (srcMap.get(idx) ?? null) : null);
    const src = (al_truthy(cached) ? cached : xalReadMatchingSource(p, h16));
    if ((src === null)) {
      return [null, ("Source changed during XAO build: " + p)];
    } else if (al_truthy(xalMayHaveDefmacroP(src))) {
      return [true, null];
    } else {
      return xalAnyHasDefmacroLoopWith(tail(fstats), srcMap);
    }
  }
}

/** Check all TOCTOU-verified manifest sources to see if any unit contains a defmacro. */
/** @caps (!fs-ro !try) */
function xalAnyHasDefmacroLoop(fstats) {
  return xalAnyHasDefmacroLoopWith(fstats, null);
}

/** Read every manifest unit source (reusing in-memory src-map when present, verified against scan-time SHA-256), returning digests and sources in order. */
/** @param {XalVeclist} fstats @param {XalStrlist} shasRev @param {XalStrlist} srcsRev @caps (!fs-ro !try) */
function xalPackageUnitSrcsLoopWith(fstats, srcMap, shasRev, srcsRev) {
  if ((fstats === null)) {
    return [reverse(shasRev), reverse(srcsRev), null];
  } else {
    const fs = head(fstats);
    const idx = al_at(fs, 0n);
    const p = al_at(fs, 1n);
    const h16 = al_at(fs, 4n);
    const cached = (al_truthy(srcMap) ? (srcMap.get(idx) ?? null) : null);
    const src = (al_truthy(cached) ? cached : xalReadMatchingSource(p, h16));
    if ((src === null)) {
      return [null, null, ("Source changed during XAO build: " + p)];
    } else {
      return xalPackageUnitSrcsLoopWith(tail(fstats), srcMap, cons(h16, shasRev), cons(src, srcsRev));
    }
  }
}

/** Read every manifest unit source (verified against its scan-time SHA-256), returning the digests and sources in order. */
/** @param {XalVeclist} fstats @param {XalStrlist} shasRev @param {XalStrlist} srcsRev @caps (!fs-ro !try) */
function xalPackageUnitSrcsLoop(fstats, shasRev, srcsRev) {
  return xalPackageUnitSrcsLoopWith(fstats, null, shasRev, srcsRev);
}

/** Extract all lowercase macro names defined inside parsed XAO macro prelude items, returning nil on non-standard items. */
function xalPreludeMacroNamesLoop(items, acc) {
  if ((items === null)) {
    return acc;
  } else {
    const it = head(items);
    if ((pairp(it) && symbolp(head(it)))) {
      const tag = stringDowncase(al_str(head(it)));
      if ((al_equal(tag, "xao-pre-item") &&
        pairp(tail(it)) &&
        pairp(tail(tail(it))) &&
        (tail(tail(tail(it))) === null))) {
        const form = nth(2n, it);
        if ((pairp(form) &&
          symbolp(head(form)) &&
          al_equal(stringDowncase(al_str(head(form))), "defmacro") &&
          pairp(tail(form)) &&
          symbolp(nth(1n, form)))) {
          return xalPreludeMacroNamesLoop(tail(items), mapPut(acc, stringDowncase(al_str(nth(1n, form))), true));
        } else {
          return xalPreludeMacroNamesLoop(tail(items), acc);
        }
      } else if ((al_equal(tag, "xao-pre-alias") ||
        (al_equal(tag, "xao-pre-types") && pairp(tail(it)) && (tail(tail(it)) === null)) ||
        (al_equal(tag, "xao-pre-mods") && pairp(tail(it)) && (tail(tail(it)) === null)))) {
        return xalPreludeMacroNamesLoop(tail(items), acc);
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Parse cached macro prelude text into a lowercase macro-name set, or return nil to force conservative full expansion. */
/** @caps !try */
function xalPreludeMacroNames(preTxt) {
  const pr = xalDupParse(preTxt);
  if (al_truthy(head(pr))) {
    return xalPreludeMacroNamesLoop(tail(pr), new Map());
  } else {
    return null;
  }
}

/** Conservatively scan a unit's source for defmacro/module/import/__xam_* /escapes/control bytes or any macro name in pmset. */
function xalUnitNeedsMexpLoop(s, i, n, pmset) {
  if ((i >= n)) {
    return null;
  } else {
    const c = al_at(s, i);
    if (((c === 32n) || (c === 10n) || (c === 9n) || (c === 13n))) {
      return xalUnitNeedsMexpLoop(s, bytesSkipWs(s, al_wrap((i + 1n))), n, pmset);
    } else if ((c < 32n)) {
      return true;
    } else if ((c === 59n)) {
      return xalUnitNeedsMexpLoop(s, xalMacSkipCmt(s, al_wrap((i + 1n)), n), n, pmset);
    } else if ((c === 34n)) {
      return xalUnitNeedsMexpLoop(s, xalMacSkipStr(s, al_wrap((i + 1n)), n), n, pmset);
    } else if (((c === 124n) || (c === 92n))) {
      return true;
    } else if (al_truthy(xalPrescanDelimP(c))) {
      return xalUnitNeedsMexpLoop(s, al_wrap((i + 1n)), n, pmset);
    } else {
      const e = xalPrescanAtomEnd(s, i, n);
      if (((e < n) &&
        ((al_at(s, e) === 124n) ||
          (al_at(s, e) === 92n) ||
          ((al_at(s, e) < 32n) &&
            (!((al_at(s, e) === 9n) || (al_at(s, e) === 10n) || (al_at(s, e) === 13n))))))) {
        return true;
      } else {
        const tok = stringDowncase(al_sub(s, i, e));
        const tl = al_len(tok);
        if ((al_equal(tok, "defmacro") || al_equal(tok, "module") || al_equal(tok, "import"))) {
          return true;
        } else if (((tl >= 6n) && al_truthy(stringEqAt(tok, 0n, "__xam_")))) {
          return true;
        } else if (pmset.has(tok)) {
          return true;
        } else {
          return xalUnitNeedsMexpLoop(s, e, n, pmset);
        }
      }
    }
  }
}

/** Return true if a unit may require xa-xao-expand-unit against prelude macro set pmset (nil pmset forces conservative true). */
function xalUnitNeedsMexpP(src, pmset) {
  if (((pmset === null) || (src === null))) {
    return true;
  } else {
    const n = al_len(src);
    return xalUnitNeedsMexpLoop(src, xalSkipShebang(src, n), n, pmset);
  }
}

/** Compute the content-addressed cache path ('xme_<sha256>.xme') for one macro-expanded unit using narrow keys. */
/** @param {string} cacheDir @param {string} compKey @param {bigint} idx @param {string} srcSha @param {string} typesSha @param {string} macSha @param {string} modsSha @returns {string} */
function xalXmePathNarrow(cacheDir, compKey, idx, srcSha, typesSha, macSha, modsSha) {
  return xalPathJoin(
    cacheDir,
    ("xme_" + xalSha256MultiHex([compKey, "xme6", al_str(idx), srcSha, typesSha, macSha, modsSha]) + ".xme")
  );
}

/** Index `(mname exps typs nullaries macs)` entries of `(xao-pre-mods (...))` into `lowercase-mname -> formatted-entry`. */
function xalIndexPreModEntries(ents, acc) {
  if ((!pairp(ents))) {
    return acc;
  } else {
    const e = head(ents);
    return xalIndexPreModEntries(tail(ents), ((pairp(e) && stringp(head(e))) ? mapPut(acc, stringDowncase(head(e)), formatSexp(e)) : acc));
  }
}

/** Partition parsed macro prelude forms into `(types-sha mod-map all-mods-sha mac-items-sha)` for narrow `.xme` keys. */
function xalSplitPreludeParts(items, typesSha, modMap, allModsSha, macAcc) {
  if ((!pairp(items))) {
    return [typesSha, modMap, allModsSha, xalSha256MultiHex(reverse(macAcc))];
  } else {
    const it = head(items);
    if ((pairp(it) && symbolp(head(it)))) {
      const tag = stringDowncase(al_str(head(it)));
      if ((al_equal(tag, "xao-pre-types") && pairp(tail(it)) && (tail(tail(it)) === null))) {
        return xalSplitPreludeParts(tail(items), xalSha256Hex(formatSexp(it)), modMap, allModsSha, macAcc);
      } else if ((al_equal(tag, "xao-pre-mods") && pairp(tail(it)) && (tail(tail(it)) === null))) {
        return xalSplitPreludeParts(tail(items), typesSha, xalIndexPreModEntries(head(tail(it)), modMap), xalSha256Hex(formatSexp(it)), macAcc);
      } else {
        return xalSplitPreludeParts(tail(items), typesSha, modMap, allModsSha, cons(formatSexp(it), macAcc));
      }
    } else {
      return xalSplitPreludeParts(tail(items), typesSha, modMap, allModsSha, cons(formatSexp(it), macAcc));
    }
  }
}

/** Parse `pre-txt` into its narrow-key prelude components; falls back cleanly to hashing full `pre-txt` if unparsable. */
/** @param {string} preTxt @param {string} preSha @caps !try @returns {readonly unknown[]} */
function xalSplitPrelude(preTxt, preSha) {
  const pr = xalDupParse(preTxt);
  if (al_truthy(head(pr))) {
    return xalSplitPreludeParts(tail(pr), "", new Map(), "", null);
  } else {
    return [preSha, new Map(), preSha, preSha];
  }
}

/**
 * Scan a unit's source for `(module ...)`, `(import M ...)`, and `M/...` references to modules in `mod-map`.
 * Returns `(values has-mod-imp ref-set conservative-p)`.
 */
/** @param {string} s @param {bigint} i @param {bigint} n @param {ReadonlyMap<string, string>} modMap @param {boolean} afterLp @param {boolean} wantImp @param {boolean} hasMi @param {XalStrset} refs */
function xalUnitModRefsLoop(s, i, n, modMap, afterLp, wantImp, hasMi, refs) {
  if ((i >= n)) {
    return [hasMi, refs, null];
  } else {
    const c = al_at(s, i);
    if (((c === 32n) || (c === 10n) || (c === 9n) || (c === 13n))) {
      return xalUnitModRefsLoop(s, bytesSkipWs(s, al_wrap((i + 1n))), n, modMap, afterLp, wantImp, hasMi, refs);
    } else if ((c < 32n)) {
      return [true, refs, true];
    } else if ((c === 59n)) {
      return xalUnitModRefsLoop(s, xalMacSkipCmt(s, al_wrap((i + 1n)), n), n, modMap, afterLp, wantImp, hasMi, refs);
    } else if ((c === 34n)) {
      return xalUnitModRefsLoop(s, xalMacSkipStr(s, al_wrap((i + 1n)), n), n, modMap, null, null, hasMi, refs);
    } else if (((c === 124n) || (c === 92n))) {
      return [true, refs, true];
    } else if ((c === 40n)) {
      return xalUnitModRefsLoop(s, al_wrap((i + 1n)), n, modMap, true, null, hasMi, refs);
    } else if (al_truthy(xalPrescanDelimP(c))) {
      return xalUnitModRefsLoop(s, al_wrap((i + 1n)), n, modMap, null, null, hasMi, refs);
    } else {
      const e = xalPrescanAtomEnd(s, i, n);
      if (((e < n) &&
        ((al_at(s, e) === 124n) ||
          (al_at(s, e) === 92n) ||
          ((al_at(s, e) < 32n) &&
            (!((al_at(s, e) === 9n) || (al_at(s, e) === 10n) || (al_at(s, e) === 13n))))))) {
        return [true, refs, true];
      } else {
        const tok = stringDowncase(al_sub(s, i, e));
        const sl = stringFind(tok, "/", 0n);
        const pfx = ((sl > 0n) ? al_sub(tok, 0n, sl) : "");
        const refs1 = (al_truthy(wantImp) ? mapPut(refs, tok, true) : refs);
        const refs2 = (((sl > 0n) && modMap.has(pfx)) ? mapPut(refs1, pfx, true) : refs1);
        const isImp = (al_truthy(afterLp) ? al_equal(tok, "import") : null);
        const isMod = (al_truthy(afterLp) ? al_equal(tok, "module") : null);
        return xalUnitModRefsLoop(s, e, n, modMap, null, isImp, (al_truthy(hasMi) ? hasMi : (al_truthy(isImp) ? isImp : isMod)), refs2);
      }
    }
  }
}

/** Compute narrow `(values unit-types-sha unit-mods-sha)` for one unit against `pre-parts`. */
/** @param {string} src @param {readonly unknown[]} preParts */
function xalUnitNarrowPreShas(src, preParts) {
  const typesSha = al_at(preParts, 0n);
  const modMap = al_at(preParts, 1n);
  const allModsSha = al_at(preParts, 2n);
  const n = al_len(src);
  const [hasMi, refs, consP] = xalUnitModRefsLoop(src, xalSkipShebang(src, n), n, modMap, null, null, null, new Map());
  if ((!al_truthy(hasMi))) {
    return ["", ""];
  } else if (al_truthy(consP)) {
    return [typesSha, allModsSha];
  } else {
    const ks = xalSortStrList(mapKeys(refs));
    const ms = xalRefModEntriesLoop(ks, modMap, null);
    return [typesSha, ((ms === null) ? "" : xalSha256MultiHex(ms))];
  }
}

/** Collect deterministic `"mname:entry"` strings for sorted referenced module names `ks`. */
/** @param {XalStrlist} ks @param {ReadonlyMap<string, string>} modMap @param {XalStrlist} acc @returns {XalStrlist} */
function xalRefModEntriesLoop(ks, modMap, acc) {
  if ((ks === null)) {
    return reverse(acc);
  } else {
    const k = head(ks);
    return xalRefModEntriesLoop(tail(ks), modMap, cons((k + ":" + al_map_get_or(modMap, k, "")), acc));
  }
}

/** Probe HMAC-authenticated .xme expanded units (keyed narrowly on imported module sigs + macro items, skipping provably no-op units) and enqueue parallel 'mexp' jobs for misses. */
/** @param {XalVeclist} fstats @param {XalStrlist} srcShas @param {XalStrlist} srcs @param {string} prePath @param {string} preSha @param {readonly unknown[]} preParts @param {string} compKey @param {string} cacheDir @param {string} compilerBin @param {string} secret @param {XalStrset} queued @param {XalVeclist} jobsRev @param {readonly unknown[]} entriesRev @caps (!fs-ro !try) */
function xalXmeCollectLoop(fstats, srcShas, srcs, pmset, prePath, preSha, preParts, compKey, cacheDir, compilerBin, secret, queued, jobsRev, entriesRev) {
  if ((fstats === null)) {
    return [reverse(jobsRev), reverse(entriesRev)];
  } else {
    const fs = head(fstats);
    const idx = al_at(fs, 0n);
    const p = al_at(fs, 1n);
    const sz = al_at(fs, 2n);
    const h16 = al_at(fs, 4n);
    const srcSha = head(srcShas);
    const src = head(srcs);
    if ((!(al_truthy(xalUnitNeedsMexpP(src, pmset))))) {
      return xalXmeCollectLoop(tail(fstats), tail(srcShas), tail(srcs), pmset, prePath, preSha, preParts, compKey, cacheDir, compilerBin, secret, queued, jobsRev, cons(cons(null, fs), entriesRev));
    } else {
      const [uTypesSha, uModsSha] = xalUnitNarrowPreShas(src, preParts);
      const xp = xalXmePathNarrow(cacheDir, compKey, idx, srcSha, uTypesSha, al_at(preParts, 3n), uModsSha);
      const need = (al_bool((!queued.has(xp))) && al_bool((!(al_truthy(xalAuthenticP(secret, xp))))));
      const queued2 = (al_truthy(need) ? mapPut(queued, xp, true) : queued);
      const jobs2 = (
        al_truthy(need)
          ? cons(
            [
              sym("mexp"),
              compilerBin,
              p,
              prePath,
              [cacheDir, idx, h16, srcSha, preSha, compKey],
              xp,
              sz,
              secret
            ],
            jobsRev
          )
          : jobsRev
      );
      return xalXmeCollectLoop(tail(fstats), tail(srcShas), tail(srcs), pmset, prePath, preSha, preParts, compKey, cacheDir, compilerBin, secret, queued2, jobs2, cons(cons(true, xp), entriesRev));
    }
  }
}

/**
 * Authenticate and hash cached .xme expanded units while collecting per-unit wave-defined macro and unqualified
 * import owners from each authenticated `.xme` header and passing skipped no-op unit fstats through directly.
 */
/** @param {readonly unknown[]} entries @param {string} secret @param {bigint} idx @param {XalStrlist} pathsRev @param {XalVeclist} fstatsRev @param {ReadonlyMap<string, bigint>} mowners @param {ReadonlyMap<string, bigint>} iowners @caps (!fs-ro !try) */
function xalXmeLoadFstats(entries, secret, idx, pathsRev, fstatsRev, mowners, iowners) {
  if ((entries === null)) {
    return [reverse(pathsRev), reverse(fstatsRev), mowners, iowners, null];
  } else {
    const ent = head(entries);
    if ((head(ent) === null)) {
      const fs = tail(ent);
      return xalXmeLoadFstats(tail(entries), secret, al_wrap((idx + 1n)), cons(al_at(fs, 1n), pathsRev), cons(fs, fstatsRev), mowners, iowners);
    } else {
      const xp = tail(ent);
      const txt = xalReadAuthentic(secret, xp);
      if ((txt === null)) {
        return [null, null, new Map(), new Map(), ("Cannot read cached macro expansion: " + xp)];
      } else {
        const meta = xalParseXmeMeta(txt);
        if ((meta === null)) {
          return [null, null, new Map(), new Map(), ("Malformed cached macro expansion metadata: " + xp)];
        } else {
          return xalXmeLoadFstats(tail(entries), secret, al_wrap((idx + 1n)), cons(xp, pathsRev), cons([idx, xp, al_len(txt), 0n, xalHash16(txt)], fstatsRev), xalPutOwner(head(meta), idx, mowners), xalPutOwner(tail(meta), idx, iowners));
        }
      }
    }
  }
}

/** Compute the per-unit prelude slice cache path (`xpu_<sha256>.xpu`), mixing unit index only when `defmacro` may appear. */
/** @param {string} cacheDir @param {string} compKey @param {bigint} idx @param {string} srcSha @param {boolean} mayMac @returns {string} */
function xalUprePath(cacheDir, compKey, idx, srcSha, mayMac) {
  const parts = (al_truthy(mayMac) ? [compKey, "xpu4", al_str(idx), srcSha] : [compKey, "xpu4", srcSha]);
  return xalPathJoin(cacheDir, ("xpu_" + xalSha256MultiHex(parts) + ".xpu"));
}

/** Validate and parse one cached `(xao-unit-pre types mods has-exp self-items need-full pub-defs ext-refs)` record. */
/** @param {string} txt @caps !try */
function xalParseUpre(txt) {
  const r = tryParseLisp(txt);
  if ((al_eq(al_at(r, 0n), sym("ok")) && pairp(al_at(r, 1n)) && (tail(al_at(r, 1n)) === null))) {
    const f = head(al_at(r, 1n));
    if ((pairp(f) &&
      al_truthy(xalXifProperListP(f)) &&
      (xalListLen(f) === 8n) &&
      symbolp(head(f)) &&
      al_equal(stringDowncase(al_str(head(f))), "xao-unit-pre"))) {
      return f;
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Clean up temporary files created by a failed or aborted `'upre` job. */
/** @param {readonly unknown[]} job @param {string} ts @caps !fs */
function xalCleanupUpreTmps(job, ts) {
  const meta = al_at(job, 4n);
  const cdir = al_at(meta, 0n);
  const idx = al_at(meta, 1n);
  const suffix = ("p" + al_str(idx) + "_" + ts + ".aln");
  sysUnlink(xalPathJoin(cdir, (".tmp_upresrc_" + suffix)));
  sysUnlink(xalPathJoin(cdir, (".tmp_upreout_" + suffix)));
  return xalCleanupAtomicTmps(al_at(job, 5n), ("upre" + al_str(idx)), ts);
}

/** Execute a `'upre` job: verify source, run `xa-xao-unit-prelude-slice`, validate, and HMAC-cache `.xpu`. */
/** @param {readonly unknown[]} job @param {string} ts @caps (!io !fs !exec) */
function xalExecUpreJobNt(job, ts) {
  const comp = al_at(job, 1n);
  const srcPath = al_at(job, 2n);
  const meta = al_at(job, 4n);
  const out = al_at(job, 5n);
  const secret = al_at(job, 7n);
  const cdir = al_at(meta, 0n);
  const idx = al_at(meta, 1n);
  const srcH16 = al_at(meta, 2n);
  const srcSha = al_at(meta, 3n);
  const source = xalReadMatchingSourceNotry(srcPath, srcH16);
  const suffix = ("p" + al_str(idx) + "_" + ts + ".aln");
  const srcTmp = xalPathJoin(cdir, (".tmp_upresrc_" + suffix));
  const outTmp = xalPathJoin(cdir, (".tmp_upreout_" + suffix));
  if (((source === null) || (!(al_equal(xalSha256Hex(source), srcSha))))) {
    return ("Source changed during XAO build: " + srcPath);
  } else {
    bytesWriteFile(source, srcTmp, 420n);
    const res = sysExec(
      [
        comp,
        "--call",
        "xa-xao-unit-prelude-slice",
        "--aln-file-arg",
        srcTmp,
        "--arg",
        al_str(idx),
        "--format-program",
        "--out",
        outTmp
      ],
      ""
    );
    const rc = head(res);
    sysUnlink(srcTmp);
    if ((!(rc === 0n))) {
      sysUnlink(outTmp);
      if (al_truthy(xalXao6MissingErrP(head(tail(res)), nth(2n, res)))) {
        return "__xal_upre_unsupported__";
      } else {
        return bytesConcat(
          [
            "Compiler failed for ",
            srcPath,
            " (prelude slice, rc=",
            al_str(rc),
            "):\nstdout: ",
            xalTailStr(head(tail(res)), 800n),
            "\nstderr: ",
            xalTailStr(nth(2n, res), 800n)
          ]
        );
      }
    } else {
      const st = sysStat(outTmp);
      if (((st === null) || (head(st) <= 0n))) {
        sysUnlink(outTmp);
        return ("Compiler produced empty prelude slice for " + srcPath);
      } else {
        const txt = readFile(outTmp);
        sysUnlink(outTmp);
        if ((xalParseUpre(txt) === null)) {
          return ("Compiler produced malformed prelude slice for " + srcPath);
        } else if (al_truthy(xalAtomicWriteAuthTs(secret, txt, out, 420n, ("upre" + al_str(idx)), ts))) {
          return null;
        } else {
          return ("Failed writing prelude slice for " + srcPath);
        }
      }
    }
  }
}

/** Probe cached per-unit `.xpu` slices and queue parallel `'upre` jobs for misses. */
/** @param {XalVeclist} fstats @param {XalStrlist} srcShas @param {XalStrlist} srcs @param {string} compKey @param {string} cacheDir @param {string} compilerBin @param {string} secret @param {XalStrset} queued @param {XalVeclist} jobsRev @param {readonly unknown[]} entriesRev @caps (!fs-ro !try) */
function xalUpreCollectLoop(fstats, srcShas, srcs, compKey, cacheDir, compilerBin, secret, queued, jobsRev, entriesRev) {
  if ((fstats === null)) {
    return [reverse(jobsRev), reverse(entriesRev)];
  } else {
    const fs = head(fstats);
    const idx = al_at(fs, 0n);
    const p = al_at(fs, 1n);
    const sz = al_at(fs, 2n);
    const h16 = al_at(fs, 4n);
    const srcSha = head(srcShas);
    const src = head(srcs);
    const xp = xalUprePath(cacheDir, compKey, idx, srcSha, xalMayHaveDefmacroP(src));
    const hit = xalReadAuthentic(secret, xp);
    if (al_truthy(hit)) {
      return xalUpreCollectLoop(tail(fstats), tail(srcShas), tail(srcs), compKey, cacheDir, compilerBin, secret, queued, jobsRev, cons(cons(sym("hit"), hit), entriesRev));
    } else {
      const need = al_bool((!queued.has(xp)));
      const queued2 = (al_truthy(need) ? mapPut(queued, xp, true) : queued);
      const jobs2 = (
        al_truthy(need)
          ? cons([sym("upre"), compilerBin, p, null, [cacheDir, idx, h16, srcSha], xp, sz, secret], jobsRev)
          : jobsRev
      );
      return xalUpreCollectLoop(tail(fstats), tail(srcShas), tail(srcs), compKey, cacheDir, compilerBin, secret, queued2, jobs2, cons(cons(sym("miss"), xp), entriesRev));
    }
  }
}

/** Merge `(name arity)` type pairs into `tmap` (last definition wins, matching `xa-xao-prescan-types`). */
function xalUpreMergeTypes(ts, tmap) {
  if ((!pairp(ts))) {
    return tmap;
  } else {
    const e = head(ts);
    const nm = ((pairp(e) && stringp(head(e))) ? stringDowncase(head(e)) : "");
    return xalUpreMergeTypes(tail(ts), ((al_len(nm) === 0n) ? tmap : mapPut(tmap, nm, e)));
  }
}

/** Convert a merged type-entry map into a deterministically sorted list of `(name arity)` pairs. */
/** @param {XalStrlist} ks */
function xalUpreTypesList(ks, tmap, acc) {
  if ((ks === null)) {
    return reverse(acc);
  } else {
    return xalUpreTypesList(tail(ks), tmap, cons((tmap.get(head(ks)) ?? null), acc));
  }
}

/** Insert a list of lowercase symbol names into a set map. */
function xalUprePutStrs(xs, acc) {
  if ((!pairp(xs))) {
    return acc;
  } else {
    return xalUprePutStrs(tail(xs), (stringp(head(xs)) ? mapPut(acc, stringDowncase(head(xs)), true) : acc));
  }
}

/** Insert qualified `mname/exp` names for each module's export list into `pub-set`. */
function xalUprePutModPubs(ms, pubSet) {
  if ((!pairp(ms))) {
    return pubSet;
  } else {
    const e = head(ms);
    const mnm = ((pairp(e) && stringp(head(e))) ? stringDowncase(head(e)) : "");
    const exps = ((pairp(e) && pairp(tail(e))) ? head(tail(e)) : null);
    return xalUprePutModPubs(tail(ms), ((al_len(mnm) === 0n) ? pubSet : xalUprePutModExps(mnm, exps, pubSet)));
  }
}

/** Insert `mnm/exp` and `@t:mnm/exp` entries for one module's export list into `pub-set`. */
/** @param {string} mnm */
function xalUprePutModExps(mnm, exps, pubSet) {
  if ((!pairp(exps))) {
    return pubSet;
  } else {
    return xalUprePutModExps(mnm, tail(exps), (
      stringp(head(exps))
        ? (() => {
          const q = (mnm + "/" + stringDowncase(head(exps)));
          return mapPut(mapPut(pubSet, q, true), ("@t:" + q), true);
        })()
        : pubSet
    ));
  }
}

/** Return true if any external macro reference in `refs` matches a public definition in `pub-set`. */
/** @param {XalStrlist} refs @returns {boolean} */
function xalUpreRefsHitPubP(refs, pubSet) {
  if ((refs === null)) {
    return null;
  } else if (pubSet.has(head(refs))) {
    return true;
  } else {
    return xalUpreRefsHitPubP(tail(refs), pubSet);
  }
}

/** Merge `(mname exps typs nullaries macs)` entries from one unit slice, rejecting duplicate module names. */
function xalUpreMergeMods(ms, seen, accRev) {
  if ((!pairp(ms))) {
    return [seen, accRev, null];
  } else {
    const e = head(ms);
    const nm = ((pairp(e) && stringp(head(e))) ? stringDowncase(head(e)) : "");
    if ((al_len(nm) === 0n)) {
      return xalUpreMergeMods(tail(ms), seen, accRev);
    } else if (seen.has(nm)) {
      return [seen, accRev, ("Module error: duplicate module " + nm)];
    } else {
      return xalUpreMergeMods(tail(ms), mapPut(seen, nm, true), cons(e, accRev));
    }
  }
}

/** Merge self-contained `xao-pre-item`/`xao-pre-alias` items, flagging duplicate exported macro names as `dup-p`. */
function xalUpreMergeItems(items, mseen, accRev, dupP) {
  if ((!pairp(items))) {
    return [mseen, accRev, dupP];
  } else {
    const it = head(items);
    const isMac = (
      pairp(it)
        ? (
          symbolp(head(it))
            ? (
              al_equal(stringDowncase(al_str(head(it))), "xao-pre-item")
                ? (
                  pairp(tail(it))
                    ? (
                      pairp(tail(tail(it)))
                        ? (() => {
                          const fm = nth(2n, it);
                          return (
                            pairp(fm) &&
                            (
                              symbolp(head(fm)) &&
                              (
                                al_equal(stringDowncase(al_str(head(fm))), "defmacro") &&
                                (pairp(tail(fm)) && symbolp(nth(1n, fm)))
                              )
                            )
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
    const mnm = (al_truthy(isMac) ? stringDowncase(al_str(nth(1n, nth(2n, it)))) : "");
    if ((al_truthy(isMac) && mseen.has(mnm))) {
      return xalUpreMergeItems(tail(items), mseen, cons(it, accRev), true);
    } else {
      return xalUpreMergeItems(tail(items), (al_truthy(isMac) ? mapPut(mseen, mnm, true) : mseen), cons(it, accRev), dupP);
    }
  }
}

/** Format a list of S-expressions separated by newlines. */
/** @returns {string} */
function xalFormatSexpLines(xs, acc) {
  if ((xs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xalFormatSexpLines(tail(xs), cons("\n", cons(formatSexp(head(xs)), acc)));
  }
}

/**
 * Load and merge all cached `.xpu` slices; returns `(values status pre-txt err)` where status is `'priv-only`, `'empty`, `'ok`, or `'full`.
 * Falls back to `'full` whenever any unit's exported macro references a symbol publicly defined by any manifest unit.
 */
/** @caps (!fs-ro !try) */
function xalUpreLoadMerge(entries, secret, tmap, mseen, modsRev, macseen, itemsRev, pubSet, extSet, hasExp, needFull) {
  if ((entries === null)) {
    const typesList = ((al_len(tmap) === 0n) ? null : xalUpreTypesList(xalSortStrList(mapKeys(tmap)), tmap, null));
    const hitPub = xalUpreRefsHitPubP(mapKeys(extSet), pubSet);
    if ((al_truthy(needFull) || al_truthy(hitPub))) {
      return [sym("full"), "", null];
    } else if ((!al_truthy(hasExp))) {
      const i1 = ((modsRev === null) ? null : [[sym("xao-pre-mods"), reverse(modsRev)]]);
      const i2 = ((typesList === null) ? i1 : cons([sym("xao-pre-types"), typesList], i1));
      if ((i2 === null)) {
        return [sym("empty"), "", null];
      } else {
        return [sym("priv-only"), xalFormatSexpLines(i2, null), null];
      }
    } else {
      const i0 = reverse(itemsRev);
      const i1 = ((modsRev === null) ? i0 : cons([sym("xao-pre-mods"), reverse(modsRev)], i0));
      const i2 = ((typesList === null) ? i1 : cons([sym("xao-pre-types"), typesList], i1));
      return [sym("ok"), xalFormatSexpLines(i2, null), null];
    }
  } else {
    const ent = head(entries);
    const txt = (al_eq(head(ent), sym("hit")) ? tail(ent) : xalReadAuthentic(secret, tail(ent)));
    if ((txt === null)) {
      return [sym("full"), "", ("Cannot read cached prelude slice: " + (al_eq(head(ent), sym("hit")) ? "<hit>" : tail(ent)))];
    } else {
      const f = xalParseUpre(txt);
      if ((f === null)) {
        return [sym("full"), "", "Malformed cached prelude slice"];
      } else {
        const tmap2 = xalUpreMergeTypes(nth(1n, f), tmap);
        const [mseen2, mods2, merr] = xalUpreMergeMods(nth(2n, f), mseen, modsRev);
        if (al_truthy(merr)) {
          return [sym("full"), "", merr];
        } else {
          const [macseen2, items2, dupP] = xalUpreMergeItems(nth(4n, f), macseen, itemsRev, null);
          const pub2 = xalUprePutModPubs(nth(2n, f), xalUprePutStrs(nth(6n, f), pubSet));
          const ext2 = xalUprePutStrs(nth(7n, f), extSet);
          return xalUpreLoadMerge(tail(entries), secret, tmap2, mseen2, mods2, macseen2, items2, pub2, ext2, (al_truthy(hasExp) ? hasExp : al_bool((!(nth(3n, f) === null)))), (al_truthy(needFull) ? needFull : ((!(nth(5n, f) === null)) ? true : dupP)));
        }
      }
    }
  }
}

/**
 * When any manifest file has a defmacro, build or assemble the prelude from cached per-unit slices (falling back to
 * whole-manifest extraction only when exported macros reference manifest-defined helpers/overrides or macro generators)
 * and expand affected units in parallel (.xme).
 */
/** @caps (!io !fs !exec !actors !try) */
function xalPrepareMacroFstatsWith(userPaths, fstats, srcMap, compKey, cacheDir, compilerBin, secret, nw) {
  const [hasMac, herr] = xalAnyHasDefmacroLoopWith(fstats, srcMap);
  if (al_truthy(herr)) {
    return [null, null, null, "", new Map(), new Map(), herr];
  } else if ((hasMac === null)) {
    return [userPaths, fstats, srcMap, "", new Map(), new Map(), null];
  } else {
    const [srcShas, srcs, cerr] = xalPackageUnitSrcsLoopWith(fstats, srcMap, null, null);
    if (al_truthy(cerr)) {
      return [null, null, null, "", new Map(), new Map(), cerr];
    } else {
      const ts = al_str(sysTimeNs());
      const [ujobs, uentries] = xalUpreCollectLoop(fstats, srcShas, srcs, compKey, cacheDir, compilerBin, secret, new Map(), null, null);
      const uerr = xalRunCompileJobs(ujobs, nw);
      if ((al_truthy(uerr) && al_equal(uerr, "__xal_upre_unsupported__"))) {
        const [effP, effF, preTxt, xmeM, xmeI, err] = xalPrepareMacroFstatsFull(userPaths, fstats, srcShas, srcs, compKey, cacheDir, compilerBin, secret, nw, ts);
        return [effP, effF, ((al_len(preTxt) === 0n) ? srcMap : null), preTxt, xmeM, xmeI, err];
      } else if (al_truthy(uerr)) {
        return [null, null, null, "", new Map(), new Map(), uerr];
      } else {
        const [ust, preTxt, merr] = xalUpreLoadMerge(uentries, secret, new Map(), new Map(), null, new Map(), null, new Map(), new Map(), null, null);
        if (al_truthy(merr)) {
          return [null, null, null, "", new Map(), new Map(), merr];
        } else if (al_eq(ust, sym("empty"))) {
          return [userPaths, fstats, srcMap, "", new Map(), new Map(), null];
        } else if ((al_eq(ust, sym("ok")) || al_eq(ust, sym("priv-only")))) {
          const [effP, effF, pt, xmeM, xmeI, err] = xalMacroFstatsFromPrelude(preTxt, userPaths, fstats, srcShas, srcs, compKey, cacheDir, compilerBin, secret, nw, ts);
          return [effP, effF, null, pt, xmeM, xmeI, err];
        } else {
          const [effP, effF, pt, xmeM, xmeI, err] = xalPrepareMacroFstatsFull(userPaths, fstats, srcShas, srcs, compKey, cacheDir, compilerBin, secret, nw, ts);
          return [effP, effF, ((al_len(pt) === 0n) ? srcMap : null), pt, xmeM, xmeI, err];
        }
      }
    }
  }
}

/**
 * Path of the authenticated memo of the macro prelude extracted from one exact ordered list of unit sources: the
 * extraction is a pure function of the compiler and those sources, so a plan miss over unchanged sources (warm objects)
 * skips re-parsing every unit in a compiler process.
 */
/** @param {string} cacheDir @param {string} compKey @param {XalStrlist} srcShas @returns {string} */
function xalPreludeMemoPath(cacheDir, compKey, srcShas) {
  return xalPathJoin(cacheDir, ("xmq_" + xalSha256MultiHex(cons(compKey, cons("xmpq1", srcShas))) + ".xmq"));
}

/** Package the unit sources (one quoted string per unit, in manifest order) as the macro-prelude extractor's input. */
/** @param {XalStrlist} srcs @param {XalStrlist} acc @returns {string} */
function xalPackageAllSrc(srcs, acc) {
  if ((srcs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xalPackageAllSrc(tail(srcs), cons("\n", cons(formatSexp(head(srcs)), acc)));
  }
}

/**
 * Run the compiler's whole-manifest macro-prelude extraction over the packaged unit sources, returning
 * (values prelude-text nil) or (values nil error).
 */
/** @param {XalStrlist} srcs @param {string} compilerBin @param {string} cacheDir @param {string} ts @caps (!fs !exec !try) */
function xalExtractMacroPrelude(srcs, compilerBin, cacheDir, ts) {
  const allTmp = xalPathJoin(cacheDir, (".tmp_mall_" + ts + ".aln"));
  const preTmp = xalPathJoin(cacheDir, (".tmp_mpre_out_" + ts + ".aln"));
  const wr = xaTry(
    (() => {
      return bytesWriteFile(xalPackageAllSrc(srcs, null), allTmp, 420n);
    })
  );
  if ((!(al_eq(al_at(wr, 0n), sym("ok"))))) {
    sysUnlink(allTmp);
    return [null, ("Failed writing macro prelude input: " + al_at(wr, 1n))];
  } else {
    const res = sysExec(
      [
        compilerBin,
        "--call",
        "xa-xao-macro-prelude-srcs",
        "--aln-file-arg",
        allTmp,
        "--format-program",
        "--out",
        preTmp
      ],
      ""
    );
    const rc = head(res);
    sysUnlink(allTmp);
    if ((!(rc === 0n))) {
      sysUnlink(preTmp);
      return [null, bytesConcat(
        [
          "Compiler failed extracting manifest macro prelude (rc=",
          al_str(rc),
          "):\nstdout: ",
          xalTailStr(head(tail(res)), 800n),
          "\nstderr: ",
          xalTailStr(nth(2n, res), 800n)
        ]
      )];
    } else {
      const st = sysStat(preTmp);
      if (((st === null) || (head(st) < 0n))) {
        sysUnlink(preTmp);
        return [null, "Compiler produced no macro prelude output"];
      } else {
        const rd = (
          (head(st) === 0n)
            ? [sym("ok"), ""]
            : xaTry(
              (() => {
                return readFile(preTmp);
              })
            )
        );
        sysUnlink(preTmp);
        if ((!(al_eq(al_at(rd, 0n), sym("ok"))))) {
          return [null, ("Failed reading macro prelude output: " + al_at(rd, 1n))];
        } else if ((!(al_eq(al_at(tryParseLisp(al_at(rd, 1n)), 0n), sym("ok"))))) {
          return [null, "Compiler produced malformed manifest macro prelude"];
        } else {
          return [al_at(rd, 1n), null];
        }
      }
    }
  }
}

/** Cache the extracted prelude (.xmp) and expand only the units that use its macros (.xme), in parallel, using narrow per-unit keys. */
/** @param {string} preTxt @param {XalStrlist} userPaths @param {XalVeclist} fstats @param {XalStrlist} srcShas @param {XalStrlist} srcs @param {string} compKey @param {string} cacheDir @param {string} compilerBin @param {string} secret @param {bigint} nw @param {string} ts @caps (!io !fs !exec !actors !try) */
function xalMacroFstatsFromPrelude(preTxt, userPaths, fstats, srcShas, srcs, compKey, cacheDir, compilerBin, secret, nw, ts) {
  if ((al_len(preTxt) === 0n)) {
    return [userPaths, fstats, "", new Map(), new Map(), null];
  } else {
    const preSha = xalSha256MultiHex([compKey, "xmac2", preTxt]);
    const prePath = xalPathJoin(cacheDir, ("xmp_" + preSha + ".xmp"));
    const existingPre = xalReadAuthentic(secret, prePath);
    const preRes = (
      ((!(existingPre === null)) && al_equal(existingPre, preTxt))
        ? [sym("ok"), true]
        : xaTry(
          (() => {
            return xalAtomicWriteAuthTs(secret, preTxt, prePath, 420n, "xmp", ts);
          })
        )
    );
    if ((!(al_eq(al_at(preRes, 0n), sym("ok"))))) {
      xalCleanupAtomicTmps(prePath, "xmp", ts);
      return [null, null, "", new Map(), new Map(), ("Failed writing macro prelude cache: " + prePath + " (" + al_at(preRes, 1n) + ")")];
    } else if ((!(al_truthy(al_at(preRes, 1n))))) {
      return [null, null, "", new Map(), new Map(), ("Failed writing macro prelude cache: " + prePath)];
    } else {
      const pmset = xalPreludeMacroNames(preTxt);
      const preParts = xalSplitPrelude(preTxt, preSha);
      const [jobs, entries] = xalXmeCollectLoop(fstats, srcShas, srcs, pmset, prePath, preSha, preParts, compKey, cacheDir, compilerBin, secret, new Map(), null, null);
      const jerr = xalRunCompileJobs(jobs, nw);
      if (al_truthy(jerr)) {
        return [null, null, "", new Map(), new Map(), jerr];
      } else {
        const [effPaths, effFstats, xmeM, xmeI, lerr] = xalXmeLoadFstats(entries, secret, 0n, null, null, new Map(), new Map());
        if (al_truthy(lerr)) {
          return [null, null, "", new Map(), new Map(), lerr];
        } else {
          return [effPaths, effFstats, preTxt, xmeM, xmeI, null];
        }
      }
    }
  }
}

/** Fallback whole-manifest prelude extraction (used only when a unit has cross-unit macro helpers/generators). */
/** @param {XalStrlist} userPaths @param {XalVeclist} fstats @param {XalStrlist} srcShas @param {XalStrlist} srcs @param {string} compKey @param {string} cacheDir @param {string} compilerBin @param {string} secret @param {bigint} nw @param {string} ts @caps (!io !fs !exec !actors !try) */
function xalPrepareMacroFstatsFull(userPaths, fstats, srcShas, srcs, compKey, cacheDir, compilerBin, secret, nw, ts) {
  const memoPath = xalPreludeMemoPath(cacheDir, compKey, srcShas);
  const memo = xalReadAuthentic(secret, memoPath);
  if ((!(memo === null))) {
    return xalMacroFstatsFromPrelude(memo, userPaths, fstats, srcShas, srcs, compKey, cacheDir, compilerBin, secret, nw, ts);
  } else {
    const [preTxt, perr] = xalExtractMacroPrelude(srcs, compilerBin, cacheDir, ts);
    if (al_truthy(perr)) {
      return [null, null, "", new Map(), new Map(), perr];
    } else {
      const mw = xaTry(
        (() => {
          return xalAtomicWriteAuthTs(secret, preTxt, memoPath, 420n, "xmq", ts);
        })
      );
      if ((al_eq(al_at(mw, 0n), sym("ok")) && al_truthy(al_at(mw, 1n)))) {
        null;
      } else {
        xalCleanupAtomicTmps(memoPath, "xmq", ts);
      }
      return xalMacroFstatsFromPrelude(preTxt, userPaths, fstats, srcShas, srcs, compKey, cacheDir, compilerBin, secret, nw, ts);
    }
  }
}

/**
 * When any manifest file has a defmacro, extract (or reuse per-unit slices) shared macro prelude (.xmp) and expand only
 * affected units in parallel (.xme).
 */
/** @param {XalStrlist} userPaths @param {XalVeclist} fstats @param {string} compKey @param {string} cacheDir @param {string} compilerBin @param {string} secret @param {bigint} nw @caps (!io !fs !exec !actors !try) */
function xalPrepareMacroFstats(userPaths, fstats, compKey, cacheDir, compilerBin, secret, nw) {
  const [effP, effF, _sm, preTxt, xmeM, xmeI, err] = xalPrepareMacroFstatsWith(userPaths, fstats, null, compKey, cacheDir, compilerBin, secret, nw);
  return [effP, effF, preTxt, xmeM, xmeI, err];
}

/** Compute each unit's obj-id, externs + XIF1 slice, and content cache key, keeping authenticated hit .xao2 bytes in raws-map and queuing parallel 'user' compile jobs for misses. */
/** @caps (!fs-ro !try) */
function xalPlanUserObjs(origPaths, paths, hashes, sizes, sums, idx, compilerBin, compilerKey, cacheDir, secret, gmap, umap, cmap, modSigMap, globalDeclsH16, ictx, tgtTag, usedIds, x2pathsRev, jobsRev, uhits, umisses, rawsMap) {
  if ((paths === null)) {
    return [reverse(x2pathsRev), reverse(jobsRev), uhits, umisses, rawsMap];
  } else {
    const origPath = head(origPaths);
    const srcPath = head(paths);
    const srcH16 = head(hashes);
    const srcSz = head(sizes);
    const sum_2 = head(sums);
    const baseId = ("o" + xalHash8(origPath) + "_");
    const objId = (usedIds.has(baseId) ? (baseId + al_str(idx) + "_") : baseId);
    const nused = mapPut(usedIds, objId, true);
    const cbin = al_at(sum_2, 5n);
    const pbin = al_at(sum_2, 10n);
    const ibin = al_at(sum_2, 6n);
    const xms = xalXifModsFor(idx, cbin, pbin, ibin, ictx);
    const xcbin = ((al_len(al_at(xms, 2n)) === 0n) ? cbin : (cbin + al_at(xms, 2n)));
    const extsRaw = (
      (al_len(ibin) === 0n)
        ? xalCollectExternsBin(xcbin, 0n, al_len(xcbin), gmap, umap, cmap, null)
        : (() => {
          const selfSigs = xalCollectTbinSet(al_at(sum_2, 4n), 0n, al_len(al_at(sum_2, 4n)), new Map());
          const em0 = xalCollectExternsMap(xcbin, 0n, al_len(xcbin), gmap, umap, cmap, new Map());
          const em1 = xalCollectImportExterns(ibin, 0n, al_len(ibin), modSigMap, selfSigs, em0);
          return xalMapToAlist(mapKeys(em1), em1, null);
        })()
    );
    const selfrec = ((al_at(ictx, 0n)).get(idx) ?? null);
    const exts = xalSortByCarStr(
      xalXifDropSelf(
        xalTgenAddExterns(extsRaw, al_at(xms, 3n)),
        xalXifSelfNames(al_at(selfrec, 2n), new Map()),
        null
      )
    );
    const extBytes = (xalFormatExterns(exts) + xalXifItemsWithPins(xalXifTextOf(xms, xcbin, ictx), xalXifPinFor(ictx, idx)));
    const keyParts = (
      (al_len(globalDeclsH16) === 0n)
        ? [compilerKey, "xif5", objId, srcH16, extBytes]
        : [compilerKey, "xif5", objId, srcH16, extBytes, globalDeclsH16]
    );
    const key16 = xalHash16Multi(keyParts);
    const rawStem = xalStripExt(xalPathBasename(origPath));
    const stem = xalSafeStem(rawStem, ("eng" + al_str(idx)));
    const x2path = xalPathJoin(cacheDir, (stem + "_" + key16 + ".xao2"));
    const rawHit = xalReadAuthentic(secret, x2path);
    if (al_truthy(rawHit)) {
      return xalPlanUserObjs(tail(origPaths), tail(paths), tail(hashes), tail(sizes), tail(sums), al_wrap((idx + 1n)), compilerBin, compilerKey, cacheDir, secret, gmap, umap, cmap, modSigMap, globalDeclsH16, ictx, tgtTag, nused, cons(x2path, x2pathsRev), jobsRev, al_wrap((uhits + 1n)), umisses, mapPut(rawsMap, x2path, rawHit));
    } else {
      const tcMode = (pairp(tgtTag) ? tail(tgtTag) : "");
      const realTgt = (pairp(tgtTag) ? head(tgtTag) : tgtTag);
      const job = [
        sym("user"),
        compilerBin,
        srcPath,
        objId,
        [stem, extBytes, cacheDir, idx, srcH16, origPath, realTgt, tcMode],
        x2path,
        srcSz,
        secret
      ];
      return xalPlanUserObjs(tail(origPaths), tail(paths), tail(hashes), tail(sizes), tail(sums), al_wrap((idx + 1n)), compilerBin, compilerKey, cacheDir, secret, gmap, umap, cmap, modSigMap, globalDeclsH16, ictx, tgtTag, nused, cons(x2path, x2pathsRev), cons(job, jobsRev), uhits, al_wrap((umisses + 1n)), rawsMap);
    }
  }
}

/** Plan all manifest user .xao2 objects using merged signatures, module index, global decl hash, and XIF1 context, returning hit raw bytes in raws-map. */
/** @caps (!fs-ro !try) */
function xalPlanAllObjs(origPaths, paths, hashes, sizes, sums, cfg, rawsMap) {
  const gmap = al_at(cfg, 3n);
  const umap = al_at(cfg, 4n);
  const cmap = al_at(cfg, 5n);
  const tgtTag = al_vec_get_or(cfg, 8n, null);
  const modSigMap = xalBuildModSigMap(sums, gmap, umap, cmap);
  const gdecls = xalCollectGlobalDeclsH16(sums, null, null);
  const r = xalPlanUserObjs(origPaths, paths, hashes, sizes, sums, 0n, al_at(cfg, 0n), al_at(cfg, 1n), al_at(cfg, 2n), al_at(cfg, 6n), gmap, umap, cmap, modSigMap, gdecls, al_at(cfg, 7n), tgtTag, new Map(), null, null, 0n, 0n, rawsMap);
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_at(r, 3n), al_at(r, 4n)];
}

/** Convert nanoseconds to rounded tenths of a millisecond for build timing summaries. */
/** @param {bigint} ns @returns {bigint} */
function xalNsToMs10(ns) {
  return al_wrap(al_div(al_wrap((ns + 50000n)), 100000n));
}

/** Format tenths of a millisecond as '<whole>.<frac>'. */
/** @param {bigint} ms10 @returns {string} */
function xalFmtMs10(ms10) {
  return (al_str(al_wrap(al_div(ms10, 10n))) + "." + al_str(al_mod(ms10, 10n)));
}

/** Clean up an unused preflight staging directory when a build aborts before ELF publication. */
/** @caps !exec */
function xalCleanupStageInfo(stageInfo) {
  if ((al_truthy(stageInfo) && al_eq(al_at(stageInfo, 0n), sym("stage")))) {
    return xalRmEmptyStage(al_at(stageInfo, 1n));
  } else {
    return null;
  }
}

/** Abort a build: drop the preflight staging dir (if any) and return `(values nil err)`. */
// local
/** @caps !exec */
function xalFailStaged(stageInfo, err) {
  xalCleanupStageInfo(stageInfo);
  return [null, err];
}

/** Shared load+link tail for both plan-hit fast path and full incremental build path */
/** @caps (!io !fs !exec !actors !try) */
function xalFinishBuildStaged(allX2s, verifiedRaws, rawsMap, meta, tTot0, scanNs, compNs, stageInfo) {
  const outElf = al_at(meta, 0n);
  const manifestPath = al_at(meta, 1n);
  const compilerBin = al_at(meta, 2n);
  const cacheDir = al_at(meta, 3n);
  const nUser = al_at(meta, 4n);
  const includeStdlib = al_at(meta, 5n);
  const hits = al_at(meta, 6n);
  const missesTot = al_at(meta, 7n);
  const uhits = al_at(meta, 8n);
  const umisses = al_at(meta, 9n);
  const rtHit = al_at(meta, 10n);
  const stdHit = al_at(meta, 11n);
  const nw = al_at(meta, 12n);
  const bssSize = al_at(meta, 13n);
  const tLoad0 = sysTimeNs();
  const effStage = (
    (al_truthy(stageInfo) && al_eq(al_at(stageInfo, 0n), sym("priv")))
      ? [sym("priv"), al_at(stageInfo, 1n), al_str(sysTimeNs())]
      : stageInfo
  );
  const [loaded, lerr] = xalLoadXao2SeqMap(al_at(meta, 14n), allX2s, verifiedRaws, rawsMap, null);
  if (al_truthy(lerr)) {
    return xalFailStaged(stageInfo, lerr);
  } else {
    const rtObj = mapPut(head(loaded), 2n, true);
    const allObjs = cons(rtObj, tail(loaded));
    const loadNs = al_wrap((sysTimeNs() - tLoad0));
    const tLink0 = sysTimeNs();
    const [lstats, lkerr] = xalLinkXaoObjectsStaged(allObjs, outElf, bssSize, nw, effStage);
    if (al_truthy(lkerr)) {
      return xalFailStaged(stageInfo, lkerr);
    } else {
      const linkNs = al_wrap((sysTimeNs() - tLink0));
      const totNs = al_wrap((sysTimeNs() - tTot0));
      return [[
        outElf,
        manifestPath,
        compilerBin,
        cacheDir,
        xalListLen(allObjs),
        nUser,
        includeStdlib,
        hits,
        missesTot,
        uhits,
        umisses,
        rtHit,
        stdHit,
        xalNsToMs10(scanNs),
        xalNsToMs10(compNs),
        xalNsToMs10(loadNs),
        xalNsToMs10(linkNs),
        xalNsToMs10(totNs),
        al_at(lstats, 1n),
        al_at(lstats, 2n),
        al_at(lstats, 3n),
        al_at(lstats, 5n),
        al_at(lstats, 6n),
        al_at(lstats, 7n),
        al_at(lstats, 8n)
      ], null];
    }
  }
}

/**
 * Main incremental build entry: returns (values stats-vec err-or-nil)
 * Reap temp files orphaned by a killed link: ONLY regular, user-owned, non-symlink files named
 * `.tmp_*` directly inside the validated cache dir and older than ALIEN_XAO_TMP_AGE_MIN minutes
 * (default 60; a non-numeric value falls back to 60). Live links keep their temps younger than that.
 */
/** @returns {string} */
function xalReapStaleTmpsScript() {
  return ("age=${ALIEN_XAO_TMP_AGE_MIN:-60}; case \"$age\" in ''|*[!0-9]*) age=60;; esac; " + "if xp_bsd; then (cd -P -- \"$directory\" && /usr/bin/find . ! -name . -prune -type f -user \"$me\" " + "-name '.tmp_*' -mmin \"+$age\" -exec /bin/rm -f -- {} +) 2>/dev/null || true; else " + "/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" " + "-name '.tmp_*' -mmin \"+$age\" -delete 2>/dev/null || true; fi; ");
}

/**
 * Remove cache files of the pre-SHA-256 formats (exact names this tool used to generate, never produced by
 * the current formats): `_sigs_v1..v5.bin`, `_plan_v1.bin`, `<stem>_<16 hex>.xao2` (current objects carry a 64-hex
 * key, so the last `_` is followed by 64 hex digits and cannot match), `xif_<16 hex>.xif`, `xme_<16 hex>.xme`.
 * Every file this tool ever wrote carries an HMAC sidecar `<file>.mac`, so a name match alone is not enough: an
 * old-format file is removed ONLY together with its regular, user-owned, non-symlink sidecar (look-alike user files
 * without a sidecar stay), and an old-format sidecar whose data file is gone is removed as an orphan.
 * Regular, user-owned, non-symlink files directly inside the validated cache dir only.
 */
/** @returns {string} */
function xalReapOldFormatScript() {
  return ("(if xp_bsd; then cd -P -- \"$directory\" || exit 1; set -- -E . ! -name . -prune -type f -user \"$me\"; else " + "set -- \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" -regextype posix-extended; fi; " + "/usr/bin/find \"$@\" -regex '.*/(_sigs_v[1-5][.]bin|_plan_v1[.]bin|[^/]+_[0-9a-f]{16}[.]xao2|xif_[0-9a-f]{16}[.]xif|xme_[0-9a-f]{16}[.]xme)([.]mac)?' " + "-exec /bin/sh -c 'for f; do case \"$f\" in " + "*.mac) d=${f%.mac}; if [ ! -e \"$d\" ] && [ ! -L \"$d\" ]; then /bin/rm -f -- \"$f\"; fi;; " + "*) m=\"$f.mac\"; if [ -f \"$m\" ] && [ ! -L \"$m\" ] && [ -O \"$m\" ]; then /bin/rm -f -- \"$f\" \"$m\"; fi;; " + "esac; done' _ {} +) 2>/dev/null || true; ");
}

/** Return true if string `s` contains `rem` consecutive lowercase hex bytes starting at `i`. */
function xalHexRunP(s, i, rem) {
  if ((rem <= 0n)) {
    return true;
  } else {
    const b = al_at(s, i);
    if ((((b >= 48n) && (b <= 57n)) || ((b >= 97n) && (b <= 102n)))) {
      return xalHexRunP(s, al_wrap((i + 1n)), al_wrap((rem - 1n)));
    } else {
      return null;
    }
  }
}

/** Return true if `s` has `_<16 lowercase hex>` immediately before `end` (matching legacy 16-hex cache keys, not 64-hex SHA-256 keys). */
function xalLegacyHex16BeforeP(s, end) {
  return (
    (end >= 18n)
      ? ((al_at(s, al_wrap((end - 17n))) === 95n) ? xalHexRunP(s, al_wrap((end - 16n)), 16n) : null)
      : null
  );
}

/** Test whether a filename matches a pre-SHA-256 legacy cache file (_sigs_v1..5, _plan_v1, or _<16 hex>.{xao2,xif,xme}[.mac]). */
function xalMayBeLegacyEntryP(name) {
  const n = al_len(name);
  if (((n >= 12n) &&
    al_truthy(stringEqAt(name, 0n, "_sigs_v")) &&
    (al_at(name, 7n) >= 49n) &&
    (al_at(name, 7n) <= 53n))) {
    return true;
  } else if (((n >= 12n) && al_truthy(stringEqAt(name, 0n, "_plan_v1.bin")))) {
    return true;
  } else if (((n >= 23n) && al_truthy(stringEqAt(name, al_wrap((n - 5n)), ".xao2")))) {
    return xalLegacyHex16BeforeP(name, al_wrap((n - 5n)));
  } else if (((n >= 27n) && al_truthy(stringEqAt(name, al_wrap((n - 9n)), ".xao2.mac")))) {
    return xalLegacyHex16BeforeP(name, al_wrap((n - 9n)));
  } else if (((n >= 22n) && al_truthy(stringEqAt(name, al_wrap((n - 4n)), ".xif")))) {
    return xalLegacyHex16BeforeP(name, al_wrap((n - 4n)));
  } else if (((n >= 26n) && al_truthy(stringEqAt(name, al_wrap((n - 8n)), ".xif.mac")))) {
    return xalLegacyHex16BeforeP(name, al_wrap((n - 8n)));
  } else if (((n >= 22n) && al_truthy(stringEqAt(name, al_wrap((n - 4n)), ".xme")))) {
    return xalLegacyHex16BeforeP(name, al_wrap((n - 4n)));
  } else if (((n >= 26n) && al_truthy(stringEqAt(name, al_wrap((n - 8n)), ".xme.mac")))) {
    return xalLegacyHex16BeforeP(name, al_wrap((n - 8n)));
  } else {
    return null;
  }
}

/** Scan sys-readdir entries of a cache directory to decide whether stale-.tmp_ or legacy-format reaping is needed. */
function xalScanReapNeedsLoop(ents, needTmp, needOld) {
  if (((ents === null) || (al_truthy(needTmp) && al_truthy(needOld)))) {
    return [needTmp, needOld];
  } else {
    const nm = head(ents);
    const nt = (al_truthy(needTmp) ? needTmp : ((al_len(nm) >= 5n) ? stringEqAt(nm, 0n, ".tmp_") : null));
    const no = (al_truthy(needOld) ? needOld : xalMayBeLegacyEntryP(nm));
    return xalScanReapNeedsLoop(tail(ents), nt, no);
  }
}

/** Inspect a directory natively with sys-readdir to skip unnecessary reap find subprocesses on clean caches. */
/** @caps (!fs-ro !try) */
function xalCacheReapNeeds(dir) {
  const rd = xaTry(
    (() => {
      return sysReaddir(dir);
    })
  );
  if (al_eq(al_at(rd, 0n), sym("ok"))) {
    return xalScanReapNeedsLoop(al_at(rd, 1n), null, null);
  } else {
    return [true, true];
  }
}

/**
 * POSIX shell snippet verifying every direct child of $directory is a regular, user-owned, non-group/world-writable, nlink==1 file
 * using one batched stat call (<=200 entries) with automatic /usr/bin/find fallback for large directories or concurrent races.
 */
function xalCheckCacheEntriesScript() {
  return ("_ce_find() { if xp_bsd; then for _ce in \"$directory\"/* \"$directory\"/.[!.]* \"$directory\"/..?*; do " + "[ -e \"$_ce\" ] || [ -L \"$_ce\" ] || continue; _cs=$(st '%u %a %h %F' \"$_ce\") || return 1; _ce_check || return 1; done; return 0; fi; " + "bad=$(/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 \\( ! -type f -o ! -uid \"$me\" -o -perm /022 -o -links +1 \\) -print -quit); [ -z \"$bad\" ]; }; " + "_ce_check() ( _nl=$(printf '\\n_'); _nl=${_nl%_}; " + "set -f; IFS=$_nl; for _ln in $_cs; do " + "_eu=${_ln%% *}; _r=${_ln#* }; _ea=${_r%% *}; _r=${_r#* }; _eh=${_r%% *}; _ef=${_r#* }; " + "[ \"$_eu\" = \"$me\" ] && [ $((0$_ea & 022)) -eq 0 ] && [ \"$_eh\" = 1 ] && " + "{ [ \"$_ef\" = 'regular file' ] || [ \"$_ef\" = 'regular empty file' ]; } || exit 1; " + "done; ); " + "set --; _cnt=0; _over=0; for _e in \"$directory\"/* \"$directory\"/.[!.]* \"$directory\"/..?*; do " + "[ -e \"$_e\" ] || [ -L \"$_e\" ] || continue; _cnt=$((_cnt+1)); if [ \"$_cnt\" -gt 200 ]; then _over=1; break; fi; " + "set -- \"$@\" \"$_e\"; done; if [ \"$_over\" -eq 1 ]; then _ce_find; elif [ $# -gt 0 ]; then " + "if _cs=$(st '%u %a %h %F' \"$@\" 2>/dev/null); then _ce_check; else _ce_find; fi; fi; ");
}

/** Tail-recursively scan a string for disallowed ASCII control bytes (NUL..US or DEL). */
function xalHasBadCtrlLoop(s, i, n) {
  if ((i >= n)) {
    return null;
  } else if (((al_at(s, i) < 32n) || (al_at(s, i) === 127n))) {
    return true;
  } else {
    return xalHasBadCtrlLoop(s, al_wrap((i + 1n)), n);
  }
}

/** Return true if a path contains unsafe ASCII control bytes. */
function xalHasBadCtrlP(s) {
  if ((s === null)) {
    return null;
  } else {
    return xalHasBadCtrlLoop(s, 0n, al_len(s));
  }
}

/** Check whether a path is non-empty and begins with '/'. */
function xalAbsPathP(p) {
  return (al_bool((!(p === null))) && (al_bool((al_len(p) > 0n)) && al_bool((al_at(p, 0n) === 47n))));
}

/** Check whether a path segment list contains "." or ".." dot segments. */
function xalHasDotSegP(segs) {
  if ((segs === null)) {
    return null;
  } else if ((al_equal(head(segs), ".") || al_equal(head(segs), ".."))) {
    return true;
  } else {
    return xalHasDotSegP(tail(segs));
  }
}

/**
 * Check via sys-lstat whether a path entry itself is a symbolic link (S_IFLNK); an entry that cannot be probed
 * (EACCES, ENOTDIR, ELOOP) counts as one, so prefix walks over user-supplied cache paths fail closed.
 */
/** @caps (!fs-ro !try) */
function xalLstatSymlinkP(p) {
  const st = xalLstatOrErr(p);
  return (
    al_eq(st, sym("err")) ||
    (al_bool((!(st === null))) && al_bool(((nth(2n, st) & 61440n) === 40960n)))
  );
}

/** Check via sys-stat whether a path exists and resolves to a directory. */
/** @caps (!fs-ro !try) */
function xalDirP(p) {
  const st = xalStatQuiet(p);
  return (al_bool((!(st === null))) && al_bool((!(nth(3n, st) === null))));
}

/** Compare needle bytes against haystack starting at byte offset pos. */
function xalMatchAtLoop(hay, pos, needle, j, nlen) {
  if ((j >= nlen)) {
    return true;
  } else if ((al_at(hay, al_wrap((pos + j))) === al_at(needle, j))) {
    return xalMatchAtLoop(hay, pos, needle, al_wrap((j + 1n)), nlen);
  } else {
    return null;
  }
}

/** Scan NUL-delimited KEY=VAL entries in /proc/self/environ for an exact variable name match. */
function xalProcEnvFindLoop(buf, pos, n, name, nlen) {
  if ((pos >= n)) {
    return null;
  } else {
    const nul = bytesFindByte(buf, pos, 0n);
    const end = ((nul < 0n) ? n : nul);
    const elen = al_wrap((end - pos));
    if (((elen > nlen) &&
      (al_at(buf, al_wrap((pos + nlen))) === 61n) &&
      al_truthy(xalMatchAtLoop(buf, pos, name, 0n, nlen)))) {
      return cons(true, al_sub(buf, al_wrap((pos + al_wrap((nlen + 1n)))), end));
    } else {
      return xalProcEnvFindLoop(buf, al_wrap((end + 1n)), n, name, nlen);
    }
  }
}

/** Look up an environment variable via /proc/self/environ without forking, falling back to /bin/sh if procfs is absent. */
/** @caps (!fs-ro !exec !try) */
function xalGetenv(name) {
  const pr = xaTry(
    (() => {
      return readFile("/proc/self/environ");
    })
  );
  if (al_eq(al_at(pr, 0n), sym("ok"))) {
    const buf = al_at(pr, 1n);
    const hit = xalProcEnvFindLoop(buf, 0n, al_len(buf), name, al_len(name));
    if ((hit === null)) {
      return null;
    } else {
      return tail(hit);
    }
  } else {
    const shCmd = "case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\"";
    const ex = sysExec(["/bin/sh", "-c", shCmd, "_", name], "");
    if ((nth(0n, ex) === 0n)) {
      return nth(1n, ex);
    } else {
      return null;
    }
  }
}

/** Read physical current working directory via sys-getcwd under xa-try, returning nil on failure. */
/** @caps (!fs-ro !try) */
function xalCurrentDir() {
  const r = xaTry(
    (() => {
      return sysGetcwd();
    })
  );
  if ((al_eq(al_at(r, 0n), sym("ok")) && al_truthy(xalAbsPathP(al_at(r, 1n))))) {
    return al_at(r, 1n);
  } else {
    return null;
  }
}

/**
 * Iteratively resolve path segments via sys-lstat and sys-readlink up to 40 symlink hops (matching readlink -f);
 * a component that cannot be probed resolves to nil like a missing one.
 */
/** @caps (!fs-ro !try) */
function xalRealpathFLoop(cur, segs, hops, wantDir) {
  if ((hops > 40n)) {
    return null;
  } else if ((segs === null)) {
    if ((al_truthy(wantDir) &&
      al_truthy((() => {
        const st = xalLstatQuiet(cur);
        return (al_bool((st === null)) || al_bool((nth(3n, st) === null)));
      })()))) {
      return null;
    } else {
      return cur;
    }
  } else {
    const seg = head(segs);
    const rem = tail(segs);
    if ((al_equal(seg, "") || al_equal(seg, "."))) {
      return xalRealpathFLoop(cur, rem, hops, wantDir);
    } else if (al_equal(seg, "..")) {
      const cst = xalLstatQuiet(cur);
      if (((cst === null) || (nth(3n, cst) === null))) {
        return null;
      } else {
        return xalRealpathFLoop(xalAbsParent(cur), rem, hops, wantDir);
      }
    } else {
      const next = (al_equal(cur, "/") ? ("/" + seg) : (cur + "/" + seg));
      const st = xalLstatQuiet(next);
      if (((!(st === null)) && ((nth(2n, st) & 61440n) === 40960n))) {
        const tgt = xalReadlinkQuiet(next);
        if (((tgt === null) || (al_len(tgt) === 0n) || al_truthy(xalHasBadCtrlP(tgt)))) {
          return null;
        } else {
          const ttrail = (al_bool((al_len(tgt) > 1n)) && al_bool((al_at(tgt, al_wrap((al_len(tgt) - 1n))) === 47n)));
          const nwant = ((rem === null) ? (al_truthy(wantDir) ? wantDir : ttrail) : wantDir);
          const tsegs = xalSplitSegs(tgt);
          const base = (al_truthy(xalAbsPathP(tgt)) ? "/" : cur);
          return xalRealpathFLoop(base, append(tsegs, rem), al_wrap((hops + 1n)), nwant);
        }
      } else if ((rem === null)) {
        if ((al_truthy(wantDir) && ((st === null) || (nth(3n, st) === null)))) {
          return null;
        } else {
          return next;
        }
      } else if (((!(st === null)) && (!(nth(3n, st) === null)))) {
        return xalRealpathFLoop(next, rem, hops, wantDir);
      } else {
        return null;
      }
    }
  }
}

/** Resolve canonical absolute path via native syscalls without forking, or return nil on failure. */
/** @caps (!fs-ro !try) */
function xalRealpathF(path) {
  if (((path === null) || (al_len(path) === 0n) || al_truthy(xalHasBadCtrlP(path)))) {
    return null;
  } else {
    const wantDir = (al_bool((al_len(path) > 1n)) && al_bool((al_at(path, al_wrap((al_len(path) - 1n))) === 47n)));
    const absP = (
      al_truthy(xalAbsPathP(path))
        ? path
        : (() => {
          const cwd = xalCurrentDir();
          if ((cwd === null)) {
            return null;
          } else {
            return xalPathJoin(cwd, path);
          }
        })()
    );
    if ((absP === null)) {
      return null;
    } else {
      return xalRealpathFLoop("/", xalSplitSegs(absP), 0n, wantDir);
    }
  }
}

/** Return POSIX logical CWD ($PWD when valid existing dir resolving to physical CWD, else physical CWD) or nil. */
/** @caps (!fs-ro !exec !try) */
function xalLogicalCwd() {
  const phys = xalCurrentDir();
  if ((phys === null)) {
    return null;
  } else {
    const pwdRaw = xalGetenv("PWD");
    if (((!(pwdRaw === null)) && al_truthy(xalAbsPathP(pwdRaw)) && (!al_truthy(xalHasBadCtrlP(pwdRaw))))) {
      const pwdClean = xalStripTrailSlashes(pwdRaw);
      if (((!al_truthy(xalHasDotSegP(xalSplitSegs(pwdClean)))) &&
        al_truthy(xalDirP(pwdClean)) &&
        al_equal(xalRealpathF(pwdClean), phys))) {
        return pwdClean;
      } else {
        return phys;
      }
    } else {
      return phys;
    }
  }
}

/** Only the protected Apple /tmp and /var aliases can be crossed by a writable cache path. */
// local
/** @param {string} path @caps !exec @returns {boolean} */
function xalOsLinkP(path) {
  return (
    (al_equal(path, "/tmp") || al_equal(path, "/var")) &&
    al_bool((head(sysExec(["/bin/sh", "-c", (xalBsdHostScript() + "os_lnk \"$1\""), "_", path], "")) === 0n))
  );
}

/** Incrementally walk an absolute path's segments with a normalized prefix stack, lstat-checking every pushed component before any '..' can pop it. */
/** @caps (!fs-ro !exec !try) */
function xalWalkAbsSymlinkStack(segs, stk) {
  if ((segs === null)) {
    return null;
  } else {
    const seg = head(segs);
    const rem = tail(segs);
    if ((al_equal(seg, "") || al_equal(seg, "."))) {
      return xalWalkAbsSymlinkStack(rem, stk);
    } else if (al_equal(seg, "..")) {
      return xalWalkAbsSymlinkStack(rem, ((stk === null) ? null : tail(stk)));
    } else {
      const next = ((stk === null) ? ("/" + seg) : (head(stk) + "/" + seg));
      if ((!al_truthy(xalLstatSymlinkP(next)))) {
        return xalWalkAbsSymlinkStack(rem, cons(next, stk));
      } else if (al_truthy(xalOsLinkP(next))) {
        return xalWalkAbsSymlinkStack(rem, [("/private" + next), "/private"]);
      } else {
        return next;
      }
    }
  }
}

/** Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot bypass symlink checks. */
/** @caps (!fs-ro !exec !try) */
function xalCheckAbsSymlinkHit(absPath) {
  return xalWalkAbsSymlinkStack(xalSplitSegs(absPath), null);
}

/** Walk every prefix of a writable cache path (expanding logical $PWD for relative paths) and return the first symlink found. */
/** @caps (!fs-ro !exec !try) */
function xalPathSymlinkHit(path) {
  if (((path === null) || (al_len(path) === 0n))) {
    return null;
  } else if (al_truthy(xalHasBadCtrlP(path))) {
    return path;
  } else {
    const p = xalStripTrailSlashes(path);
    if (al_truthy(xalAbsPathP(p))) {
      return xalCheckAbsSymlinkHit(p);
    } else {
      const lcwd = xalLogicalCwd();
      if ((lcwd === null)) {
        return path;
      } else {
        return xalCheckAbsSymlinkHit(xalPathJoin(lcwd, p));
      }
    }
  }
}

/** Verify symlink-free prefixes, ancestor ownership/permissions, and 0700 private cache directory integrity, then reap stale temps and legacy cache files. */
/** @caps (!fs-ro !exec !try) */
function xalPrepareCacheDir(path) {
  if (((path === null) ||
    (al_len(path) === 0n) ||
    al_truthy(xalHasBadCtrlP(path)) ||
    (!(xalPathSymlinkHit(path) === null)))) {
    return null;
  } else {
    const cpath = xalStripTrailSlashes(path);
    const lst = xalLstatOrErr(cpath);
    if ((al_eq(lst, sym("err")) || (al_truthy(lst) && ((nth(2n, lst) & 61440n) === 40960n)))) {
      return null;
    } else {
      const [needTmp, needOld] = ((al_truthy(lst) && al_truthy(nth(3n, lst))) ? xalCacheReapNeeds(cpath) : [null, null]);
      const check = ("set -eu; umask 077; LC_ALL=C; export LC_ALL; " + xalBsdHostScript() + xalBsdStatScript() + xalBsdRealpathScript() + xalChkPfxScript() + "chk_pfx \"$1\"; [ ! -L \"$1\" ]; directory=$(_rp_m \"$1\"); chk_pfx \"$directory\"; " + xalShMeScript() + xalCheckAncestorsScript() + "[ -d \"$directory\" ] || _mkdir \"$directory\"; chk_pfx \"$directory\"; [ ! -L \"$directory\" ]; " + "_ds=$(st '%u %a' \"$directory\"); set -- $_ds; [ \"$1\" = \"$me\" ]; { [ \"$2\" = 700 ] || [ \"$2\" = 2700 ]; }; " + xalCheckCacheEntriesScript() + (al_truthy(needTmp) ? xalReapStaleTmpsScript() : "") + (al_truthy(needOld) ? xalReapOldFormatScript() : "") + "printf %s \"$directory\"");
      const res = sysExec(["/bin/sh", "-c", check, "_", cpath], "");
      if ((head(res) === 0n)) {
        return head(tail(res));
      } else {
        return null;
      }
    }
  }
}

/** Strip trailing '/' bytes from a non-root path. */
function xalStripTrailSlashesLoop(p, hi) {
  if (((hi > 1n) && (al_at(p, al_wrap((hi - 1n))) === 47n))) {
    return xalStripTrailSlashesLoop(p, al_wrap((hi - 1n)));
  } else {
    return al_sub(p, 0n, hi);
  }
}

/** Return path with redundant trailing '/' characters removed while preserving "/". */
function xalStripTrailSlashes(p) {
  const n = al_len(p);
  if ((n <= 1n)) {
    return p;
  } else {
    return xalStripTrailSlashesLoop(p, n);
  }
}

/** Tail-recursively split a POSIX path string on '/' into non-empty segments. */
function xalSplitSegsLoop(s, i, n, start, acc) {
  if ((i >= n)) {
    return reverse(((i > start) ? cons(al_sub(s, start, i), acc) : acc));
  } else if ((al_at(s, i) === 47n)) {
    const acc2 = ((i > start) ? cons(al_sub(s, start, i), acc) : acc);
    return xalSplitSegsLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), acc2);
  } else {
    return xalSplitSegsLoop(s, al_wrap((i + 1n)), n, start, acc);
  }
}

/** Split a POSIX path on '/' into non-empty components. */
function xalSplitSegs(s) {
  return xalSplitSegsLoop(s, 0n, al_len(s), 0n, null);
}

/** Pop the last segment of an absolute canonical path, clamping at "/". */
function xalAbsParent(cur) {
  const n = al_len(cur);
  if ((n <= 1n)) {
    return "/";
  } else {
    const idx = xalRfindByte(cur, 47n, al_wrap((n - 1n)));
    if ((idx <= 0n)) {
      return "/";
    } else {
      return al_sub(cur, 0n, idx);
    }
  }
}

/**
 * Walk canonical path segments via sys-lstat and sys-readlink (up to 40 symlink hops), matching realpath -m; a
 * component that cannot be probed (EACCES, ENOTDIR, ELOOP) yields nil, so callers take the /bin/sh fallback.
 */
/** @caps (!fs-ro !try) */
function xalRealpathMLoop(cur, segs, hops) {
  if ((hops > 40n)) {
    return null;
  } else if ((segs === null)) {
    return cur;
  } else {
    const seg = head(segs);
    const rem = tail(segs);
    if ((al_equal(seg, "") || al_equal(seg, "."))) {
      return xalRealpathMLoop(cur, rem, hops);
    } else if (al_equal(seg, "..")) {
      return xalRealpathMLoop(xalAbsParent(cur), rem, hops);
    } else {
      const nextP = (al_equal(cur, "/") ? ("/" + seg) : (cur + "/" + seg));
      const st = xalLstatOrErr(nextP);
      if (al_eq(st, sym("err"))) {
        return null;
      } else if (((!(st === null)) && ((nth(2n, st) & 61440n) === 40960n))) {
        const target = xalReadlinkQuiet(nextP);
        if (((target === null) ||
          (al_len(target) === 0n) ||
          al_truthy(xalHasNulP(target, 0n, al_len(target))))) {
          return null;
        } else {
          const base = ((al_at(target, 0n) === 47n) ? "/" : cur);
          return xalRealpathMLoop(base, append(xalSplitSegs(target), rem), al_wrap((hops + 1n)));
        }
      } else {
        return xalRealpathMLoop(nextP, rem, hops);
      }
    }
  }
}

/**
 * Canonicalize path using native syscalls without forking (matching realpath -m), returning nil on symlink loop, NUL,
 * an unreadable working directory, or a component that cannot be probed.
 */
/** @caps (!fs-ro !try) */
function xalRealpathMissing(path) {
  if (((path === null) || (al_len(path) === 0n) || al_truthy(xalHasNulP(path, 0n, al_len(path))))) {
    return null;
  } else {
    const absP = (
      (al_at(path, 0n) === 47n)
        ? path
        : (() => {
          const cwd = xalCurrentDir();
          if (((cwd === null) || (al_len(cwd) === 0n))) {
            return null;
          } else if (al_equal(cwd, "/")) {
            return ("/" + path);
          } else {
            return (cwd + "/" + path);
          }
        })()
    );
    if ((absP === null)) {
      return null;
    } else {
      return xalRealpathMLoop("/", xalSplitSegs(absP), 0n);
    }
  }
}

/** Natively compute (values out_r out_p out_d) matching xal-sh-resolve-out-script without forking. */
/** @caps (!fs-ro !try) */
function xalResolveOutNative(out) {
  if (((out === null) || (al_len(out) === 0n))) {
    return [null, null, null];
  } else {
    const outR = xalRealpathMissing(out);
    if ((outR === null)) {
      return [null, null, null];
    } else {
      const tpath = xalStripTrailSlashes(out);
      const tn = al_len(tpath);
      const sl = xalRfindByte(tpath, 47n, al_wrap((tn - 1n)));
      if (al_equal(tpath, "/")) {
        return [outR, "/", "/"];
      } else if ((sl >= 0n)) {
        const d = ((sl === 0n) ? "/" : al_sub(tpath, 0n, sl));
        const b = al_sub(tpath, al_wrap((sl + 1n)), tn);
        const outP = xalRealpathMissing(d);
        if ((outP === null)) {
          return [null, null, null];
        } else {
          const outD = (((al_len(b) === 0n) || al_equal(b, ".")) ? outP : (al_equal(b, "..") ? xalRealpathMissing((outP + "/..")) : (al_equal(outP, "/") ? ("/" + b) : (outP + "/" + b))));
          if ((outD === null)) {
            return [null, null, null];
          } else {
            return [outR, outP, outD];
          }
        }
      } else if ((al_equal(tpath, ".") || al_equal(tpath, ".."))) {
        const outP = xalRealpathMissing(".");
        if ((outP === null)) {
          return [null, null, null];
        } else {
          return [outR, outP, outR];
        }
      } else {
        const outP = xalRealpathMissing(".");
        if ((outP === null)) {
          return [null, null, null];
        } else {
          return [outR, outP, (al_equal(outP, "/") ? ("/" + tpath) : (outP + "/" + tpath))];
        }
      }
    }
  }
}

/** Check whether canonical path a equals or lies inside canonical directory b. */
function xalInDirP(a, b) {
  const la = al_len(a);
  const lb = al_len(b);
  if (al_equal(a, b)) {
    return true;
  } else if (al_equal(b, "/")) {
    return true;
  } else if (((la > lb) && al_truthy(stringEqAt(a, 0n, b)) && (al_at(a, lb) === 47n))) {
    return true;
  } else {
    return null;
  }
}

/** Return true only if both stat records exist and match on size, mtime, mode, and is-dir (necessary condition for hardlink -ef). */
function xalStatMayBeEfP(st1, st2) {
  return (
    al_bool((!(st1 === null))) &&
    (
      al_bool((!(st2 === null))) &&
      (
        al_bool((head(st1) === head(st2))) &&
        (
          al_bool((head(tail(st1)) === head(tail(st2)))) &&
          (al_bool((nth(2n, st1) === nth(2n, st2))) && al_equal(nth(3n, st1), nth(3n, st2)))
        )
      )
    )
  );
}

/** Read /proc/self/environ under xa-try, returning the raw NUL-delimited buffer or nil. */
/** @caps (!fs-ro !try) */
function xalReadProcEnv() {
  const r = xaTry(
    (() => {
      return readFile("/proc/self/environ");
    })
  );
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    return al_at(r, 1n);
  } else {
    return null;
  }
}

/** Scan a NUL-delimited /proc/self/environ buffer for 'KEY=' and return its value or nil. */
function xalEnvGetLoop(buf, pos, n, pfx, plen) {
  if ((pos >= n)) {
    return null;
  } else {
    const nul = bytesFindByte(buf, pos, 0n);
    const end = ((nul < 0n) ? n : nul);
    const nxt = ((nul < 0n) ? n : al_wrap((nul + 1n)));
    if (((al_wrap((end - pos)) >= plen) && al_truthy(stringEqAt(buf, pos, pfx)))) {
      return al_sub(buf, al_wrap((pos + plen)), end);
    } else {
      return xalEnvGetLoop(buf, nxt, n, pfx, plen);
    }
  }
}

/** Look up an environment variable name in a /proc/self/environ buffer, returning nil if absent. */
function xalEnvGet(envBuf, name) {
  if ((envBuf === null)) {
    return null;
  } else {
    const pfx = (name + "=");
    return xalEnvGetLoop(envBuf, 0n, al_len(envBuf), pfx, al_len(pfx));
  }
}

/** Derive (values key-file-path explicit-p) from /proc/self/environ matching xal-cache-secret-script. */
function xalDefaultKeyFromEnv(envBuf) {
  const akf = xalEnvGet(envBuf, "ALIEN_XAO_KEY_FILE");
  if ((al_truthy(akf) && (al_len(akf) > 0n))) {
    return [akf, true];
  } else {
    const xdg = xalEnvGet(envBuf, "XDG_CONFIG_HOME");
    if ((al_truthy(xdg) && (al_len(xdg) > 0n))) {
      return [(xdg + "/alien/xao-cache.key"), null];
    } else {
      const hm = xalEnvGet(envBuf, "HOME");
      if ((al_truthy(hm) && (al_len(hm) > 0n))) {
        return [(hm + "/.config/alien/xao-cache.key"), null];
      } else {
        return [null, null];
      }
    }
  }
}

/** Strip trailing LF bytes from a key file read natively so it matches POSIX $(cat -- "$kf"). */
function xalTrimTrailLf(s, hi) {
  if (((hi > 0n) && (al_at(s, al_wrap((hi - 1n))) === 10n))) {
    return xalTrimTrailLf(s, al_wrap((hi - 1n)));
  } else {
    return al_sub(s, 0n, hi);
  }
}

/** Return the POSIX shell snippet canonicalizing --out-elf into target realpath (out_r), parent realpath (out_p), and symlink-preserving path (out_d). */
/** @returns {string} */
function xalShResolveOutScript() {
  return (xalBsdHostScript() + xalBsdRealpathScript() + "[ -n \"$out\" ] || exit 2; " + "out_r=$(_rp_m \"$out\") || exit 2; t=$out; while [ \"${t%/}\" != \"$t\" ] && [ \"$t\" != \"/\" ]; do t=${t%/}; done; " + "case \"$t\" in /) out_p=/; out_d=/ ;; */*) d=${t%/*}; d=${d:-/}; b=${t##*/}; out_p=$(_rp_m \"$d\") || exit 2; " + "case \"$b\" in ''|.) out_d=$out_p ;; ..) out_d=$(_rp_m \"$out_p/..\") || exit 2 ;; *) out_d=${out_p%/}/$b ;; esac ;; " + ".|..) out_p=$(_rp_m .) || exit 2; out_d=$out_r ;; *) out_p=$(_rp_m .) || exit 2; out_d=${out_p%/}/$t ;; esac; ");
}

/** Turn a tagged cache-alias probe result (key:/plan:/cache:/stage:) into a clear error message. */
/** @param {string} raw @returns {string} */
function xalFormatCacheAlias(raw) {
  if (((al_len(raw) >= 4n) && al_equal(al_sub(raw, 0n, 4n), "key:"))) {
    return ("XAO output aliases the XAO cache key file: " + al_sub(raw, 4n, al_len(raw)));
  } else if (((al_len(raw) >= 5n) && al_equal(al_sub(raw, 0n, 5n), "plan:"))) {
    return ("XAO output aliases the XAO cache plan file: " + al_sub(raw, 5n, al_len(raw)));
  } else if (((al_len(raw) >= 6n) && al_equal(al_sub(raw, 0n, 6n), "cache:"))) {
    return ("XAO output aliases the XAO cache directory or a file inside it: " + al_sub(raw, 6n, al_len(raw)));
  } else if (((al_len(raw) >= 6n) && al_equal(al_sub(raw, 0n, 6n), "stage:"))) {
    return ("XAO output aliases the XAO private staging directory: " + al_sub(raw, 6n, al_len(raw)));
  } else {
    return ("XAO output aliases an XAO cache path: " + raw);
  }
}

/** Shell fallback for xal-output-cache-alias used only on symlink loops, missing /proc/self/environ, or hardlink stat collisions. */
/** @caps !exec */
function xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir) {
  const check = ("out=$1; cdir=$2; kf=$3; pf=$4; sdir=$5; " + xalShResolveOutScript() + "in_dir() { [ \"$1\" = \"$2\" ] && return 0; case \"$2\" in /) return 0;; *) case \"$1\" in \"$2\"/*) return 0;; esac;; esac; return 1; }; " + "same_p() { [ \"$out\" -ef \"$1\" ] && return 0; r=$(_rp_m \"$1\") || exit 2; [ \"$out_r\" = \"$r\" ] || [ \"$out_d\" = \"$r\" ]; }; " + "if [ -z \"$kf\" ]; then " + "if [ -n \"${ALIEN_XAO_KEY_FILE:-}\" ]; then kf=$ALIEN_XAO_KEY_FILE; " + "elif [ -n \"${XDG_CONFIG_HOME:-}\" ]; then kf=$XDG_CONFIG_HOME/alien/xao-cache.key; " + "elif [ -n \"${HOME:-}\" ]; then kf=$HOME/.config/alien/xao-cache.key; fi; fi; " + "if [ -n \"$kf\" ] && same_p \"$kf\"; then printf 'key:%s' \"$kf\" || exit 2; exit 0; fi; " + "if [ -n \"$pf\" ] && same_p \"$pf\"; then printf 'plan:%s' \"$pf\" || exit 2; exit 0; fi; " + "if [ -n \"$cdir\" ]; then cr=$(_rp_m \"$cdir\") || exit 2; " + "if [ \"$out\" -ef \"$cdir\" ] || in_dir \"$out_r\" \"$cr\" || in_dir \"$out_d\" \"$cr\" || in_dir \"$out_p\" \"$cr\"; then printf 'cache:%s' \"$cr\" || exit 2; exit 0; fi; fi; " + "if [ -n \"$sdir\" ]; then sr=$(_rp_m \"$sdir\") || exit 2; " + "if [ \"$out\" -ef \"$sdir\" ] || in_dir \"$out_r\" \"$sr\" || in_dir \"$out_d\" \"$sr\" || in_dir \"$out_p\" \"$sr\"; then printf 'stage:%s' \"$sr\" || exit 2; exit 0; fi; fi; " + "exit 1");
  const res = sysExec(
    [
      "/bin/sh",
      "-c",
      check,
      "_",
      output,
      ((cacheDir === null) ? "" : cacheDir),
      ((keyPath === null) ? "" : keyPath),
      ((planPath === null) ? "" : planPath),
      ((stagingDir === null) ? "" : stagingDir)
    ],
    ""
  );
  if ((head(res) === 0n)) {
    return [xalFormatCacheAlias(head(tail(res))), null];
  } else if ((head(res) === 1n)) {
    return [null, null];
  } else {
    return [null, "Cannot check XAO output against XAO cache paths"];
  }
}

/** Check whether a single target path aliases output natively (returns 'yes, 'no, or 'fallback for hardlink/symlink-loop). */
/** @caps (!fs-ro !try) */
function xalNativeSameP(outR, outD, outSt, target) {
  const tr = xalRealpathMissing(target);
  if ((tr === null)) {
    return sym("fallback");
  } else if ((al_equal(outR, tr) || al_equal(outD, tr))) {
    return sym("yes");
  } else if ((al_truthy(outSt) && al_truthy(xalStatMayBeEfP(outSt, xalStatQuiet(target))))) {
    return sym("fallback");
  } else {
    return sym("no");
  }
}

/** Check whether a directory target aliases or encloses output natively (returns (values 'yes|'no|'fallback canon-dir)). */
/** @caps (!fs-ro !try) */
function xalNativeInDirP(outR, outP, outD, outSt, dir) {
  const dr = xalRealpathMissing(dir);
  if ((dr === null)) {
    return [sym("fallback"), null];
  } else if ((al_truthy(xalInDirP(outR, dr)) ||
    al_truthy(xalInDirP(outD, dr)) ||
    al_truthy(xalInDirP(outP, dr)))) {
    return [sym("yes"), dr];
  } else if ((al_truthy(outSt) && al_truthy(xalStatMayBeEfP(outSt, xalStatQuiet(dir))))) {
    return [sym("fallback"), dr];
  } else {
    return [sym("no"), dr];
  }
}

/**
 * Refuse --out-elf aliasing the cache key file, plan file, cache dir (or any path inside it),
 * or the private staging dir: natively with zero forks, falling back to /bin/sh only on symlink loops or hardlink stat collisions.
 */
/** @caps (!fs-ro !exec !try) */
function xalOutputCacheAlias(output, cacheDir, keyPath, planPath, stagingDir) {
  const [outR, outP, outD] = xalResolveOutNative(output);
  if ((outR === null)) {
    return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir);
  } else {
    const envBuf = (((keyPath === null) || (al_len(keyPath) === 0n)) ? xalReadProcEnv() : null);
    const kf = ((al_truthy(keyPath) && (al_len(keyPath) > 0n)) ? keyPath : ((envBuf === null) ? null : (() => {
      const [dkf, _exp] = xalDefaultKeyFromEnv(envBuf);
      return (al_truthy(dkf) ? dkf : "");
    })()));
    if ((kf === null)) {
      return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir);
    } else {
      const outSt = xalStatQuiet(output);
      const kres = ((al_len(kf) > 0n) ? xalNativeSameP(outR, outD, outSt, kf) : sym("no"));
      if (al_eq(kres, sym("yes"))) {
        return [xalFormatCacheAlias(("key:" + kf)), null];
      } else if (al_eq(kres, sym("fallback"))) {
        return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir);
      } else {
        const pres = (
          (al_truthy(planPath) && (al_len(planPath) > 0n))
            ? xalNativeSameP(outR, outD, outSt, planPath)
            : sym("no")
        );
        if (al_eq(pres, sym("yes"))) {
          return [xalFormatCacheAlias(("plan:" + planPath)), null];
        } else if (al_eq(pres, sym("fallback"))) {
          return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir);
        } else {
          const [cres, cr] = (
  (al_truthy(cacheDir) && (al_len(cacheDir) > 0n))
    ? xalNativeInDirP(outR, outP, outD, outSt, cacheDir)
    : [sym("no"), null]
);
          if (al_eq(cres, sym("yes"))) {
            return [xalFormatCacheAlias(("cache:" + cr)), null];
          } else if (al_eq(cres, sym("fallback"))) {
            return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir);
          } else {
            const [sres, sr] = (
  (al_truthy(stagingDir) && (al_len(stagingDir) > 0n))
    ? xalNativeInDirP(outR, outP, outD, outSt, stagingDir)
    : [sym("no"), null]
);
            if (al_eq(sres, sym("yes"))) {
              return [xalFormatCacheAlias(("stage:" + sr)), null];
            } else if (al_eq(sres, sym("fallback"))) {
              return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir);
            } else {
              return [null, null];
            }
          }
        }
      }
    }
  }
}

/** Check in bounded argv batches (falling back to size 1 on E2BIG) whether --out-elf aliases any build input file. */
/** @param {string} output @param {XalStrlist} inputs @param {bigint} batchSize @caps !exec */
function xalOutputInputAliasLoop(output, inputs, batchSize) {
  if ((inputs === null)) {
    return [null, null];
  } else {
    const [batch, remaining] = xalSplitPrefix(inputs, batchSize, null);
    const check = ("out=$1; shift; " + xalShResolveOutScript() + (
      pairp(tail(batch))
        ? ("check_batch() { resolved=$(_rp_m \"$@\" && printf .) || return; " + "nl='\n'; alias=; for input do case $resolved in *\"$nl\"*) ;; *) return;; esac; " + "in_r=${resolved%%\"$nl\"*}; resolved=${resolved#*\"$nl\"}; " + "if [ -z \"$alias\" ] && { [ \"$out\" -ef \"$input\" ] || [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; }; then alias=$input; fi; " + "done; [ \"$resolved\" = . ] || return; [ -n \"$alias\" ] || exit 1; printf %s \"$alias\" || exit 2; exit 0; }; " + "check_batch \"$@\"; ")
        : ""
    ) + "for input do if [ \"$out\" -ef \"$input\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; " + "in_r=$(_rp_m \"$input\") || exit 2; if [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; done; exit 1");
    const res = sysExec(cons("/bin/sh", cons("-c", cons(check, cons("_", cons(output, batch))))), "");
    if ((head(res) === 0n)) {
      return [head(tail(res)), null];
    } else if ((head(res) === 1n)) {
      return xalOutputInputAliasLoop(output, remaining, batchSize);
    } else if (pairp(tail(batch))) {
      return xalOutputInputAliasLoop(output, inputs, 1n);
    } else {
      return [null, "Cannot check XAO output against build inputs"];
    }
  }
}

/** Scan input paths natively against resolved output path, collecting only hardlink stat-collision candidates for shell -ef verification. */
/** @caps (!fs-ro !try) */
function xalOutputInputAliasNativeLoop(inputs, outR, outD, outSt, needEf) {
  if ((inputs === null)) {
    return [null, reverse(needEf), null];
  } else {
    const inp = head(inputs);
    const inR = xalRealpathMissing(inp);
    if ((inR === null)) {
      return [null, inputs, true];
    } else if ((al_equal(outR, inR) || al_equal(outD, inR))) {
      return [inp, null, null];
    } else if ((al_truthy(outSt) && al_truthy(xalStatMayBeEfP(outSt, xalStatQuiet(inp))))) {
      return xalOutputInputAliasNativeLoop(tail(inputs), outR, outD, outSt, cons(inp, needEf));
    } else {
      return xalOutputInputAliasNativeLoop(tail(inputs), outR, outD, outSt, needEf);
    }
  }
}

/** Verify --out-elf does not alias the compiler binary, manifest, or any manifest source file (zero forks unless hardlink stat match or symlink loop). */
/** @caps (!fs-ro !exec !try) */
function xalOutputInputAlias(output, inputs) {
  const [outR, _outP, outD] = xalResolveOutNative(output);
  if ((outR === null)) {
    return xalOutputInputAliasLoop(output, inputs, 16n);
  } else {
    const [hit, needEf, fullFb] = xalOutputInputAliasNativeLoop(inputs, outR, outD, xalStatQuiet(output), null);
    if (al_truthy(hit)) {
      return [hit, null];
    } else if (al_truthy(fullFb)) {
      return xalOutputInputAliasLoop(output, inputs, 16n);
    } else if ((needEf === null)) {
      return [null, null];
    } else {
      return xalOutputInputAliasLoop(output, inputs, 16n);
    }
  }
}

/**
 * Normalize target triples (x86_64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios,
 * aarch64-apple-ios-sim, x86_64-pc-windows-msvc) or return nil on invalid targets.
 */
/** @param {string} tgt */
function xalNormTarget(tgt) {
  if ((al_equal(tgt, "x86_64-linux") || al_equal(tgt, "x86-64-linux"))) {
    return "x86_64-linux";
  } else if ((al_equal(tgt, "aarch64-linux") ||
    al_equal(tgt, "arm64-linux") ||
    al_equal(tgt, "aarch64") ||
    al_equal(tgt, "arm64"))) {
    return "aarch64-linux";
  } else if ((al_equal(tgt, "aarch64-apple-darwin") ||
    al_equal(tgt, "arm64-darwin") ||
    al_equal(tgt, "macos-arm64") ||
    al_equal(tgt, "arm64-apple-darwin"))) {
    return "aarch64-apple-darwin";
  } else if ((al_equal(tgt, "aarch64-apple-ios") ||
    al_equal(tgt, "arm64-ios") ||
    al_equal(tgt, "arm64-apple-ios"))) {
    return "aarch64-apple-ios";
  } else if ((al_equal(tgt, "aarch64-apple-ios-sim") ||
    al_equal(tgt, "arm64-ios-sim") ||
    al_equal(tgt, "arm64-apple-ios-sim"))) {
    return "aarch64-apple-ios-sim";
  } else if ((al_equal(tgt, "x86_64-pc-windows-msvc") ||
    al_equal(tgt, "x86-64-pc-windows-msvc") ||
    al_equal(tgt, "x86-64-windows") ||
    al_equal(tgt, "x86_64-windows") ||
    al_equal(tgt, "win64"))) {
    return "x86_64-pc-windows-msvc";
  } else {
    return null;
  }
}

/**
 * Single-shell combined fast-path preflight verifying cache-dir, key-file, cache entries, and out-dir ancestors in ONE /usr/bin/stat call.
 * Returns (values status private-dir key-path secret stage-info) where status is 'ok, 'fallback, 'bad-cache, 'bad-key, or 'bad-out.
 */
/** @caps (!fs-ro !exec !try) */
function xalPreflightBuild(cacheDir, outElf) {
  if (((cacheDir === null) ||
    (al_len(cacheDir) === 0n) ||
    al_truthy(xalHasBadCtrlP(cacheDir)) ||
    (!(xalPathSymlinkHit(cacheDir) === null)))) {
    return [sym("bad-cache"), null, null, null, null];
  } else {
    const envBuf = xalReadProcEnv();
    const cdirClean = xalStripTrailSlashes(cacheDir);
    const cdirLst = xalLstatOrErr(cdirClean);
    if ((envBuf === null)) {
      return [sym("fallback"), null, null, null, null];
    } else if ((al_eq(cdirLst, sym("err")) || (al_truthy(cdirLst) && ((nth(2n, cdirLst) & 61440n) === 40960n)))) {
      return [sym("bad-cache"), null, null, null, null];
    } else {
      const [rawKf, _expKf] = xalDefaultKeyFromEnv(envBuf);
      const rawKd = (
        (al_truthy(rawKf) && (al_len(rawKf) > 1n) && (al_at(rawKf, 0n) === 47n))
          ? xalStripTrailSlashes(xalPathDirname(rawKf))
          : null
      );
      const rawOd = xalPathDirname(outElf);
      const cdirR = ((al_truthy(cdirLst) && al_truthy(nth(3n, cdirLst))) ? xalRealpathMissing(cdirClean) : null);
      const kdLst = (al_truthy(rawKd) ? xalLstatQuiet(rawKd) : null);
      const kdSym = (al_truthy(kdLst) ? al_bool(((nth(2n, kdLst) & 61440n) === 40960n)) : null);
      const kdirR = (
        (al_truthy(kdLst) && al_truthy(nth(3n, kdLst)) && (!al_truthy(kdSym)))
          ? xalRealpathMissing(rawKd)
          : null
      );
      const kfR = (al_truthy(kdirR) ? xalPathJoin(kdirR, xalPathBasename(rawKf)) : null);
      const kfLst = (al_truthy(kfR) ? xalLstatQuiet(kfR) : null);
      const odR = xalRealpathMissing(rawOd);
      const odSt = (al_truthy(odR) ? xalStatQuiet(odR) : null);
      if (al_truthy(kdSym)) {
        return [sym("bad-key"), null, null, null, null];
      } else if (((cdirR === null) ||
        (kdirR === null) ||
        (kfR === null) ||
        (kfLst === null) ||
        (!((nth(2n, kfLst) & 61440n) === 32768n)) ||
        (odR === null) ||
        (odSt === null) ||
        (!(al_truthy(nth(3n, odSt)))))) {
        return [sym("fallback"), null, null, null, null];
      } else {
        const [needTmp, needOld] = xalCacheReapNeeds(cdirR);
        const script = ("set -eu; umask 077; LC_ALL=C; export LC_ALL; " + "rc=$1; cdir=$2; rkd=$3; kdir=$4; kf=$5; odir=$6; " + xalBsdHostScript() + xalChkPfxScript() + xalShMeScript() + xalPgsafeDefsScript() + "chk_pfx \"$rc\" && { [ \"$rc\" = \"$cdir\" ] || chk_pfx \"$cdir\"; } || exit 11; " + "[ ! -L \"$rc\" ] && [ -d \"$cdir\" ] && [ ! -L \"$cdir\" ] || exit 11; " + "[ ! -L \"$rkd\" ] && [ -d \"$kdir\" ] && [ ! -L \"$kdir\" ] && [ -f \"$kf\" ] && [ ! -L \"$kf\" ] || exit 12; " + "[ -d \"$odir\" ] && [ ! -L \"$odir\" ] || exit 10; " + "set -- \"$cdir\" \"$kdir\" \"$kf\" \"$odir\"; " + "_n_c=0; _p=$cdir; while :; do set -- \"$@\" \"$_p\"; _n_c=$((_n_c+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; " + "_n_k=0; _p=$kdir; while :; do set -- \"$@\" \"$_p\"; _n_k=$((_n_k+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; " + "_n_o=0; _p=$odir; while :; do set -- \"$@\" \"$_p\"; _n_o=$((_n_o+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; " + "_n_e=0; _over=0; " + "for _e in \"$cdir\"/* \"$cdir\"/.[!.]* \"$cdir\"/..?*; do " + "case \"${_e##*/}\" in '*'|'.[!.]*'|'..?*') [ -e \"$_e\" ] || [ -L \"$_e\" ] || continue;; esac; " + "_n_e=$((_n_e+1)); if [ \"$_n_e\" -gt 200 ]; then _over=1; break; fi; " + "set -- \"$@\" \"$_e\"; done; " + "if [ \"$_over\" -eq 1 ]; then exit 10; fi; " + "_st=$(/usr/bin/stat -c '%u %a %h %F' -- \"$@\" 2>/dev/null) || exit 10; " + "_nl=$(printf '\\n_'); _nl=${_nl%_}; " + "_k=0; _e1=$((4+_n_c)); _e2=$((_e1+_n_k)); _e3=$((_e2+_n_o)); _ou=; _oa=; " + "chk_anc() { [ \"$_f\" = directory ] || exit $2; " + "[ \"$_u\" = \"$me\" ] || [ \"$_u\" = 0 ] || exit $2; " + "[ $((0$_a & 022)) -eq 0 ] || [ $((0$_a & 01000)) -ne 0 ] || pgsafe \"$1\" \"$_a\" || exit $2; }; " + "set -f; IFS=$_nl; for _ln in $_st; do _k=$((_k+1)); [ $# -gt 0 ] || exit 10; " + "_u=${_ln%% *}; _r=${_ln#* }; _a=${_r%% *}; _r=${_r#* }; _h=${_r%% *}; _f=${_r#* }; " + "if [ \"$_k\" -eq 1 ]; then [ \"$_f\" = directory ] && [ \"$_u\" = \"$me\" ] && { [ \"$_a\" = 700 ] || [ \"$_a\" = 2700 ]; } || exit 11; " + "elif [ \"$_k\" -eq 2 ]; then [ \"$_f\" = directory ] && [ \"$_u\" = \"$me\" ] && [ $((0$_a & 022)) -eq 0 ] || exit 12; " + "elif [ \"$_k\" -eq 3 ]; then [ \"$_u\" = \"$me\" ] && [ $((0$_a & 077)) -eq 0 ] && [ \"$_h\" = 1 ] && " + "{ [ \"$_f\" = 'regular file' ] || [ \"$_f\" = 'regular empty file' ]; } || exit 12; " + "elif [ \"$_k\" -eq 4 ]; then [ \"$_f\" = directory ] || exit 13; _ou=$_u; _oa=$_a; " + "elif [ \"$_k\" -le \"$_e1\" ]; then chk_anc \"$1\" 11; " + "elif [ \"$_k\" -le \"$_e2\" ]; then chk_anc \"$1\" 12; " + "elif [ \"$_k\" -le \"$_e3\" ]; then chk_anc \"$1\" 13; " + "else [ \"$_u\" = \"$me\" ] && [ $((0$_a & 022)) -eq 0 ] && [ \"$_h\" = 1 ] && " + "{ [ \"$_f\" = 'regular file' ] || [ \"$_f\" = 'regular empty file' ]; } || exit 11; fi; " + "shift; done; unset IFS; set +f; " + "[ \"$_k\" -eq $((_e3+_n_e)) ] && [ $# -eq 0 ] || exit 10; " + "directory=$cdir; " + (al_truthy(needTmp) ? xalReapStaleTmpsScript() : "") + (al_truthy(needOld) ? xalReapOldFormatScript() : "") + "if [ \"$_ou\" = \"$me\" ] && [ $((0$_oa & 022)) -eq 0 ]; then " + "printf 'P%s' \"$odir\"; " + "else _sd=$(/usr/bin/mktemp -d -- \"$odir/.alien-xao.XXXXXXXX\") || exit 13; printf 'S%s' \"$_sd\"; fi");
        const res = sysExec(["/bin/sh", "-c", script, "_", cdirClean, cdirR, rawKd, kdirR, kfR, odR], "");
        const rc = head(res);
        const out = head(tail(res));
        if ((rc === 11n)) {
          return [sym("bad-cache"), null, null, null, null];
        } else if ((rc === 12n)) {
          return [sym("bad-key"), null, null, null, null];
        } else if ((rc === 13n)) {
          return [sym("bad-out"), null, null, null, null];
        } else if (((!(rc === 0n)) || (al_len(out) < 2n))) {
          return [sym("fallback"), null, null, null, null];
        } else {
          const rawSec = xalReadInput(kfR);
          const sec = (al_truthy(rawSec) ? xalTrimTrailLf(rawSec, al_len(rawSec)) : null);
          const tag = al_at(out, 0n);
          const spath = al_sub(out, 1n, al_len(out));
          const sinfo = ((tag === 80n) ? [sym("priv"), spath, ""] : [sym("stage"), spath]);
          if (((sec === null) || (al_len(sec) < 32n))) {
            xalCleanupStageInfo(sinfo);
            return [sym("bad-key"), null, null, null, null];
          } else {
            return [sym("ok"), cdirR, kfR, sec, sinfo];
          }
        }
      }
    }
  }
}

/**
 * Diagnose a --cache-dir that exists but cannot be searched, or that sits below a directory that cannot be searched,
 * returning a clear error string (nil when the directory is accessible or does not exist yet).
 */
/** @param {string} cacheDir @caps (!fs-ro !try) */
function xalCacheDirAccessErr(cacheDir) {
  const c = xalStripTrailSlashes(cacheDir);
  const st = xalLstatOrErr(c);
  if (al_eq(st, sym("err"))) {
    return ("Cannot access XAO cache directory (permission denied or not a directory): " + cacheDir);
  } else if ((al_truthy(st) &&
    al_truthy(nth(3n, st)) &&
    al_eq(xalLstatOrErr(xalPathJoin(c, ".")), sym("err")))) {
    return ("Cannot access XAO cache directory (permission denied): " + cacheDir);
  } else {
    return null;
  }
}

/** Run the independent filesystem preflight while the coordinator hashes compiler bytes. */
// local
/** @param {Pid} parent @param {string} cacheDir @param {string} outElf @caps (!fs-ro !exec !actors !try) */
function xalPreflightWorker(parent, cacheDir, outElf) {
  const res = xaTry(
    (() => {
      const [status, dir, key, secret, stage] = xalPreflightBuild(cacheDir, outElf);
      return [status, dir, key, secret, stage];
    })
  );
  return send(parent, [sym("xal-preflight"), self(), res]);
}

/**
 * Keep the compiler snapshot local; only the small preflight result crosses an actor boundary.
 * Serial/one-worker builds and small compiler files keep the cheaper sequential path.
 */
// local
/** @param {string} cacheDir @param {string} outElf @param {string} target @param {string} tcMode @param {string} bytes @param {bigint} workers @caps (!fs-ro !exec !actors !try) */
function xalPreflightAndKey(cacheDir, outElf, target, tcMode, bytes, workers) {
  if (((!(workers === 1n)) && (al_len(bytes) >= 4194304n))) {
    const worker = spawn(xalPreflightWorker, [self(), cacheDir, outElf]);
    const compKey = xalCompilerCacheKeyTc(target, tcMode, bytes);
    const r = (() => {
      const __xar_msg = recv(); // recv-match
      if ((Array.isArray(__xar_msg) && __xar_msg.length === 3 && (__xar_msg[0] === sym("xal-preflight")) && true && true)) {
        const pid = __xar_msg[1];
        const result = __xar_msg[2];
        if (al_equal(pid, worker)) {
          return result;
        }
      }
      return null;
    })();
    if (al_eq(al_at(r, 0n), sym("ok"))) {
      const p = al_at(r, 1n);
      return [al_at(p, 0n), al_at(p, 1n), al_at(p, 2n), al_at(p, 3n), al_at(p, 4n), compKey];
    } else {
      throw new Error(al_at(r, 1n));
    }
  } else {
    const [pstat, pdir, kp, sec, sinfo] = xalPreflightBuild(cacheDir, outElf);
    return [pstat, pdir, kp, sec, sinfo, null];
  }
}

/** Encode typechecking, verification, float contraction, `-O2`, `--acr`/`--acr-coop`, and AArch64 LSE into the cache key. */
/** @param {string} tcMode @param {boolean} verifyIr @param {string} fpc @param {boolean} o2 @param {string} acrMode @param {string} a64Lse @returns {string} */
function xalCompilerBuildModeEx(tcMode, verifyIr, fpc, o2, acrMode, a64Lse) {
  const m0 = xalCompilerBuildMode(tcMode, verifyIr, fpc);
  const m1 = (al_truthy(o2) ? (m0 + "+O2") : m0);
  const m2 = (al_equal(acrMode, "acr") ? (m1 + "+acr") : (al_equal(acrMode, "acr-coop") ? (m1 + "+acr-coop") : m1));
  return xalCompilerBuildModeLse(m2, a64Lse);
}

/** Detect the `+O2` optimization suffix in a compiler build mode. */
/** @param {string} mode @returns {boolean} */
function xalO2ModeP(mode) {
  return al_bool((stringFind(mode, "+O2", 0n) >= 0n));
}

/** Recover the ACR runtime mode (`"acr-coop"`, `"acr"`, or `""`) from a compiler build mode. */
/** @param {string} mode @returns {string} */
function xalAcrModeOf(mode) {
  if ((stringFind(mode, "+acr-coop", 0n) >= 0n)) {
    return "acr-coop";
  } else if ((stringFind(mode, "+acr", 0n) >= 0n)) {
    return "acr";
  } else {
    return "";
  }
}

/** Recover the AArch64 LSE override flag (`"--no-a64-lse"`, `"--a64-lse"`, or `nil`) from a compiler build mode. */
// local
/** @param {string} mode @returns {unknown} */
function xalA64LseDdFlag(mode) {
  if ((stringFind(mode, "+no-a64-lse", 0n) >= 0n)) {
    return "--no-a64-lse";
  } else if ((stringFind(mode, "+a64-lse", 0n) >= 0n)) {
    return "--a64-lse";
  } else {
    return null;
  }
}

/** Recover the AArch64 dotprod override flag (`"--no-a64-dotprod"`, `"--a64-dotprod"`, or `nil`) from a build mode. */
// local
/** @param {string} mode @returns {unknown} */
function xalA64DpDdFlag(mode) {
  if ((stringFind(mode, "+no-a64-dotprod", 0n) >= 0n)) {
    return "--no-a64-dotprod";
  } else if ((stringFind(mode, "+a64-dotprod", 0n) >= 0n)) {
    return "--a64-dotprod";
  } else {
    return null;
  }
}

/** Compiler flags after `--` forwarded to user and stdlib compilation jobs (`--verify-ir` first for `xa-cli-verify-ir-p`). */
/** @param {string} mode @returns {XalStrlist} */
function xalBuildDdFlagsExt(mode) {
  const acr = xalAcrModeOf(mode);
  const lse = xalA64LseDdFlag(mode);
  const dp = xalA64DpDdFlag(mode);
  return append(
    (al_truthy(xalVerifyIrModeP(mode)) ? ["--verify-ir"] : null),
    append(
      ((stringFind(mode, "+fp-contract=fast", 0n) >= 0n) ? ["--fp-contract=fast"] : null),
      append(
        (al_truthy(xalO2ModeP(mode)) ? ["-O2"] : null),
        append(
          (al_equal(acr, "acr") ? ["--acr"] : (al_equal(acr, "acr-coop") ? ["--acr-coop"] : null)),
          append((al_truthy(lse) ? [lse] : null), (al_truthy(dp) ? [dp] : null))
        )
      )
    )
  );
}

/** Cache key for `_runtime_acr_<sha>.xao2`: keyed per compiler binary and target so one ACR runtime serves all modes. */
/** @param {string} target @param {string} compKey @returns {string} */
function xalRtAcrKey(target, compKey, compBytes) {
  if (stringp(compBytes)) {
    return xalHash16Multi([xalCacheFormatVer(), target, "acr-rt1", sha256(compBytes)]);
  } else {
    return compKey;
  }
}

/** Probe before using the post-delimiter flag that older compilers would silently ignore. */
// local
/** @param {string} compiler @caps !exec @returns {boolean} */
function xalCompilerVerifyIrP(compiler) {
  const r = sysExec([compiler, "--call", "xa-cli-verify-ir-p", "--", "--verify-ir"], "");
  return (al_bool((head(r) === 0n)) && al_equal(nth(1n, r), "t\n"));
}

/** Build with a compiler mode that encodes typechecking and optional IR verification for the cache. */
/** @caps (!io !fs !exec !actors !try) */
function xalBuildManifestTargetTc(manifestPath, outElf, compilerBin, cacheDir, wbPair, target, tcMode) {
  const ntgt = xalNormTarget((((target === null) || al_equal(target, "")) ? "x86_64-linux" : target));
  const tcm = (((tcMode === null) || al_equal(tcMode, "")) ? "" : tcMode);
  const cacc = (((cacheDir === null) || al_equal(cacheDir, "")) ? null : xalCacheDirAccessErr(cacheDir));
  if ((ntgt === null)) {
    return [null, ("Invalid target (expected x86_64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim, or x86_64-pc-windows-msvc): " + target)];
  } else if (al_truthy(cacc)) {
    return [null, cacc];
  } else {
    const bytes = xalReadInput(compilerBin);
    if ((bytes === null)) {
      return [null, ("Cannot read native compiler: " + compilerBin)];
    } else {
      const prePlan = xalPathJoin(cacheDir, xalPlanFileNameFor(ntgt));
      const [calias, cerr] = xalOutputCacheAlias(outElf, cacheDir, null, prePlan, null);
      if (al_truthy(cerr)) {
        return [null, cerr];
      } else if (al_truthy(calias)) {
        return [null, calias];
      } else {
        const [upaths, merr] = xalReadManifest(manifestPath);
        const [ialias, ierr] = (
  (!al_truthy(merr))
    ? xalOutputInputAlias(outElf, cons(compilerBin, cons(manifestPath, upaths)))
    : [null, null]
);
        if (al_truthy(merr)) {
          return [null, merr];
        } else if (al_truthy(ierr)) {
          return [null, ierr];
        } else if (al_truthy(ialias)) {
          return [null, ("XAO output aliases a build input: " + ialias)];
        } else {
          const [pstat, pdir, kp, sec, sinfo, preKey] = xalPreflightAndKey(cacheDir, outElf, ntgt, tcm, bytes, head(wbPair));
          if (al_eq(pstat, sym("bad-cache"))) {
            return [null, "XAO cache must be a private, user-owned directory containing regular cache files"];
          } else if (al_eq(pstat, sym("bad-key"))) {
            return [null, "Cannot establish the private XAO cache authentication key (set ALIEN_XAO_KEY_FILE to a 0600 user-owned file in a private directory)"];
          } else if (al_eq(pstat, sym("bad-out"))) {
            return [null, "Cannot stage XAO output under an untrusted or inaccessible directory"];
          } else if (al_eq(pstat, sym("ok"))) {
            const key = (al_truthy(preKey) ? preKey : xalCompilerCacheKeyTc(ntgt, tcm, bytes));
            const sdir = ((al_truthy(sinfo) && al_eq(al_at(sinfo, 0n), sym("stage"))) ? al_at(sinfo, 1n) : null);
            return xalBuildManifestPrivate(manifestPath, outElf, [null, key, compilerBin, sec, ntgt, kp, sdir, bytes, sinfo, upaths, tcm], pdir, wbPair);
          } else {
            const privateDir = xalPrepareCacheDir(cacheDir);
            if ((privateDir === null)) {
              return [null, "XAO cache must be a private, user-owned directory containing regular cache files"];
            } else {
              const [secret, keyPath, serr] = xalResolveCacheSecretWithPath();
              if (al_truthy(serr)) {
                return [null, serr];
              } else {
                const key = (al_truthy(preKey) ? preKey : xalCompilerCacheKeyTc(ntgt, tcm, bytes));
                return xalBuildManifestPrivate(manifestPath, outElf, [null, key, compilerBin, secret, ntgt, keyPath, null, bytes, null, upaths, tcm], privateDir, wbPair);
              }
            }
          }
        }
      }
    }
  }
}

/** Top-level incremental manifest builder defaulting to normal typechecking. */
/** @caps (!io !fs !exec !actors !try) */
function xalBuildManifestTarget(manifestPath, outElf, compilerBin, cacheDir, wbPair, target) {
  return xalBuildManifestTargetTc(manifestPath, outElf, compilerBin, cacheDir, wbPair, target, "");
}

/** Dedicated background actor compiling _runtime.xao2 concurrently with macro expansion, signature scanning, and _stdlib. */
/** @param {Pid} parent @param {readonly unknown[]} job @caps (!io !fs !exec !actors !try) */
function xalRtCompileWorker(parent, job) {
  const err = xalExecCompileJob(job);
  return send(parent, [sym("rt-done"), self(), err]);
}

/** Wait for the background _runtime compilation actor (if spawned) and return its error status. */
/** @caps !actors */
function xalJoinRtActor(rtPid) {
  if ((rtPid === null)) {
    return null;
  } else {
    const __xar_msg = recv(); // recv-match
    if ((Array.isArray(__xar_msg) && __xar_msg.length === 3 && (__xar_msg[0] === sym("rt-done")) && true && true)) {
      const pid = __xar_msg[1];
      const err = __xar_msg[2];
      if (al_equal(pid, rtPid)) {
        return err;
      }
    }
    return null;
  }
}

/** Execute the full incremental cache-miss pipeline: macro expansion, XSG8 sig scan, overlapped _stdlib + XIF1 interfaces, and parallel user .xao2 builds. */
/** @caps (!io !fs !exec !actors !try) */
function xalIncrPipeline(userPaths, fstats, srcMap, rtX2, rtHit, rtRaw, rtSeqJob, manifestPath, outElf, compilerBin, compKey, compilerLabel, secret, target, isA64, cacheDir, nw, bssSize, tScan0, tcMode) {
  return xalLetChain(
    xalPipeFail(),
    nUser(xalListLen(userPaths))(
      bindOk(
        effPaths(effFstats, effSrcMap, preTxt, xmeMowners, xmeIowners, macErr),
        xalPrepareMacroFstatsWith(userPaths, fstats, srcMap, compKey, cacheDir, compilerBin, secret, nw)
      ),
      sigCachePath(xalPathJoin(cacheDir, xalSigFileNameFor(target))),
      sigCache0(xalLoadSigCache(secret, sigCachePath)),
      (() => {
        const [hashes, sizes, hitMap, misses] = xalPrepAllSources(userPaths, effFstats, sigCache0);
        return null;
      })(),
      missMap(xalRunScanMissesWith(misses, nw, effSrcMap)),
      changed(xalFirstMissingScan(misses, missMap)),
      failWhen(changed, ("Source changed during XAO build: " + changed)),
      (() => {
        const [sums, sigCache1, hasStdParse] = xalMergeAllSummaries(userPaths, hitMap, missMap, sigCache0);
        return null;
      })(),
      _sv(((!(misses === null)) ? xalSaveSigCache(secret, sigCachePath, sigCache1) : null)),
      includeStdlib(al_bool((!al_truthy(hasStdParse)))),
      scanNs(al_wrap((sysTimeNs() - tScan0))),
      tComp0(sysTimeNs()),
      stdX2(xalPathJoin(cacheDir, ("_stdlib_" + compKey + ".xao2"))),
      stdRaw0((al_truthy(includeStdlib) ? xalReadAuthentic(secret, stdX2) : null)),
      stdHit((al_truthy(includeStdlib) ? al_bool((!(stdRaw0 === null))) : true)),
      stdEntry((al_equal(target, "aarch64-linux") ? "xa-compile-stdlib-xao-a64" : "xa-compile-stdlib-xao-air-x64")),
      bj0(
        (
          (al_truthy(includeStdlib) && (!al_truthy(stdHit)))
            ? [[sym("base"), compilerBin, stdEntry, "_stdlib", cacheDir, stdX2, 500000n, secret, tcMode]]
            : null
        )
      ),
      baseJobs((al_truthy(rtSeqJob) ? cons(rtSeqJob, bj0) : bj0)),
      (() => {
        const [xifJobs, xifXps] = xalXifCollectLoopWith(
        userPaths,
        effPaths,
        hashes,
        sizes,
        0n,
        compKey,
        cacheDir,
        compilerBin,
        secret,
        effSrcMap,
        null,
        null
      );
        return null;
      })(),
      failIf(xalRunCompileJobs(append(baseJobs, xifJobs), nw)),
      stdRaw(((al_truthy(includeStdlib) && (stdRaw0 === null)) ? xalReadAuthentic(secret, stdX2) : stdRaw0)),
      bindOk(
        stdObj(serr),
        (
          al_truthy(includeStdlib)
            ? (
              (stdRaw === null)
                ? [null, ("Missing or unauthenticated XAO2 cache file: " + stdX2)]
                : xalDecodeXao2Safe(stdRaw)
            )
            : [null, null]
        )
      ),
      gmap0(
        (
          al_truthy(includeStdlib)
            ? (() => {
              const eb = al_at(stdObj, 14n);
              return xalSeedStdlibSigs(eb, 0n, al_len(eb), new Map());
            })()
            : new Map()
        )
      ),
      umap0((al_truthy(includeStdlib) ? xalUnpackU64Map(al_at(stdObj, 16n)) : new Map())),
      cmap0((al_truthy(includeStdlib) ? xalUnpackU64Map(al_at(stdObj, 18n)) : new Map())),
      (() => {
        const [gmap1, umap, cmap] = xalMergeAllSigs(sums, gmap0, umap0, cmap0);
        return null;
      })(),
      bindOk(imap0(lerr), xalXifLoadAll(xifXps, secret, 0n, new Map())),
      failIf(
        al_or(
          xalXifDupCheck(0n, al_len(xifXps), imap0, userPaths, new Map()),
          () => (
            al_truthy(xalXifAnyTraitP(0n, al_len(xifXps), imap0))
              ? (() => {
                const nU = al_len(xifXps);
                const modExps = xalPreludeModExports(preTxt, xalImapModExports(0n, nU, imap0, new Map()));
                const mowners = xalMergeOwnerMap(
                  xmeMowners,
                  xalPreludeMacroOwners(preTxt, nUser, xalMacroOwnerMap(userPaths, 0n, new Map()))
                );
                const iowners = xalMergeOwnerMap(xmeIowners, xalImportOwnerMap(userPaths, modExps, 0n, new Map()));
                const sowners = xalScopeOwnerMap(userPaths, modExps, 0n, new Map());
                return xalXifTraitCollideCheckWith(imap0, sums, nU, userPaths, mowners, iowners, sowners);
              })()
              : null
          )
        )
      ),
      bindOk(
        imap(rerr),
        xalXifRefine(
          imap0,
          xalXifContext(imap0, nUser, new Map()),
          sums,
          userPaths,
          effPaths,
          hashes,
          sizes,
          compKey,
          cacheDir,
          compilerBin,
          secret,
          effSrcMap,
          nw
        )
      ),
      sovr(xalStdlibOverrides(sums, gmap0, new Map())),
      ictx(
        xalXifWithPins(
          xalXifContext(imap, nUser, xalSigStdlibOverrides(0n, nUser, imap, gmap0, sovr)),
          xalDbasePins(imap0, nUser)
        )
      ),
      (() => {
        const [gmap, umap2, cmap1] = xalSigOverrideSigs(mapKeys(al_at(ictx, 2n)), al_at(ictx, 2n), al_at(ictx, 4n), sovr, xalXifSeedGmap(mapKeys(al_at(ictx, 2n)), al_at(ictx, 2n), gmap1), umap, cmap);
        return null;
      })(),
      cmap2(xalXifSeedImplCaps(mapKeys(al_at(ictx, 2n)), al_at(ictx, 2n), cmap1)),
      raws0(
        (() => {
          const m0 = (al_truthy(rtRaw) ? mapPut(new Map(), rtX2, rtRaw) : new Map());
          if (al_truthy(stdRaw)) {
            return mapPut(m0, stdX2, stdRaw);
          } else {
            return m0;
          }
        })()
      ),
      (() => {
        const [userX2s, compJobs, uhits, umisses, rawsMap] = xalPlanAllObjs(userPaths, effPaths, hashes, sizes, sums, [compilerBin, compKey, cacheDir, gmap, umap2, cmap2, secret, ictx, cons(target, tcMode)], raws0);
        return null;
      })(),
      failIf(xalRunCompileJobs(compJobs, nw)),
      allX2s(cons(rtX2, (al_truthy(includeStdlib) ? cons(stdX2, userX2s) : userX2s))),
      btot(al_wrap((1n + (al_truthy(includeStdlib) ? 1n : 0n)))),
      bhits(al_wrap(((al_truthy(rtHit) ? 1n : 0n) + ((al_truthy(includeStdlib) && al_truthy(stdHit)) ? 1n : 0n)))),
      hits(al_wrap((bhits + uhits))),
      missesTot(al_wrap((al_wrap((btot - bhits)) + umisses))),
      meta(
        [
          outElf,
          manifestPath,
          compilerLabel,
          cacheDir,
          nUser,
          includeStdlib,
          hits,
          missesTot,
          uhits,
          umisses,
          rtHit,
          stdHit,
          nw,
          bssSize,
          secret
        ]
      )
    ),
    [allX2s, meta, scanNs, tComp0, null, rawsMap]
  );
}

/** Wrap an incremental-pipeline error in its 6-slot result vector `#(nil nil 0 0 err nil)`. */
// local
/** @returns {readonly unknown[]} */
function xalPipeFail(err) {
  return [null, null, 0n, 0n, err, null];
}

/**
 * Validate target/mode flags (`-O2` works on x86_64-linux and aarch64-linux; `--acr` is x86_64-linux only)
 * and probe the exact compiler snapshot before enabling verified jobs.
 */
/** @caps (!io !fs !exec !actors !try) */
function xalRunMissBuild(userPaths, fstats, srcMap, mkey, planPath, manifestPath, outElf, compilerBin, compBytes, compKey, compilerLabel, secret, target, isA64, cacheDir, nw, bssSize, tTot0, tScan0, stageInfo, tcMode) {
  if ((al_truthy(isA64) && (!(al_equal(xalAcrModeOf(tcMode), ""))))) {
    return xalFailStaged(stageInfo, "--acr / --acr-coop in alien-link is currently supported for x86_64-linux only");
  } else if ((al_truthy(xalVerifyIrModeP(tcMode)) && (!al_truthy(xalCompilerVerifyIrP(compilerBin))))) {
    return xalFailStaged(stageInfo, "Compiler does not support --verify-ir");
  } else {
    return xalRunMissBuildChecked(userPaths, fstats, srcMap, mkey, planPath, manifestPath, outElf, compilerBin, compBytes, compKey, compilerLabel, secret, target, isA64, cacheDir, nw, bssSize, tTot0, tScan0, stageInfo, tcMode);
  }
}

/** Execute the object pipeline with the accepted compiler and save the authenticated plan. */
// local
/** @caps (!io !fs !exec !actors !try) */
function xalRunMissBuildChecked(userPaths, fstats, srcMap, mkey, planPath, manifestPath, outElf, compilerBin, compBytes, compKey, compilerLabel, secret, target, isA64, cacheDir, nw, bssSize, tTot0, tScan0, stageInfo, tcMode) {
  const acrP = al_bool((!(al_equal(xalAcrModeOf(tcMode), ""))));
  const rtX2 = (
    al_truthy(acrP)
      ? xalPathJoin(cacheDir, ("_runtime_acr_" + xalRtAcrKey(target, compKey, compBytes) + ".xao2"))
      : xalPathJoin(cacheDir, ("_runtime_" + compKey + ".xao2"))
  );
  const rtRaw = xalReadAuthentic(secret, rtX2);
  const rtHit = al_bool((!(rtRaw === null)));
  const rtEntry = (al_equal(target, "aarch64-linux") ? "xa-compile-rt-xao-a64" : (al_truthy(acrP) ? "xa-compile-rt-acr-xao-air-x64" : "xa-compile-rt-xao-air-x64"));
  const rtBmode = (
    al_truthy(isA64)
      ? (() => {
        const m0 = ((stringFind(tcMode, "+no-a64-lse", 0n) >= 0n) ? "+no-a64-lse" : ((stringFind(tcMode, "+a64-lse", 0n) >= 0n) ? "+a64-lse" : ""));
        const m1 = ((stringFind(tcMode, "+no-a64-dotprod", 0n) >= 0n) ? (m0 + "+no-a64-dotprod") : ((stringFind(tcMode, "+a64-dotprod", 0n) >= 0n) ? (m0 + "+a64-dotprod") : m0));
        if (al_equal(m1, "")) {
          return null;
        } else {
          return m1;
        }
      })()
      : null
  );
  const rtJob = (
    (!al_truthy(rtHit))
      ? (
        al_truthy(rtBmode)
          ? [
            sym("base"),
            compilerBin,
            rtEntry,
            (al_truthy(acrP) ? "_runtime_acr" : "_runtime"),
            cacheDir,
            rtX2,
            200000n,
            secret,
            rtBmode
          ]
          : [
            sym("base"),
            compilerBin,
            rtEntry,
            (al_truthy(acrP) ? "_runtime_acr" : "_runtime"),
            cacheDir,
            rtX2,
            200000n,
            secret
          ]
      )
      : null
  );
  const rtPid = ((al_truthy(rtJob) && (nw > 1n)) ? spawn(xalRtCompileWorker, [self(), rtJob]) : null);
  const rtSeqJob = ((al_truthy(rtJob) && (nw <= 1n)) ? rtJob : null);
  const pres = xalT21aRunPipe(
    (() => {
      return xalIncrPipeline(userPaths, fstats, srcMap, rtX2, rtHit, rtRaw, rtSeqJob, manifestPath, outElf, compilerBin, compKey, compilerLabel, secret, target, isA64, cacheDir, nw, bssSize, tScan0, tcMode);
    })
  );
  const rtErr = xalJoinRtActor(rtPid);
  const pipeErr = al_at(pres, 4n);
  if (al_truthy(pipeErr)) {
    return xalFailStaged(stageInfo, pipeErr);
  } else if (al_truthy(rtErr)) {
    return xalFailStaged(stageInfo, rtErr);
  } else {
    const allX2s = al_at(pres, 0n);
    const meta = al_at(pres, 1n);
    const scanNs = al_at(pres, 2n);
    const compNs = al_wrap((sysTimeNs() - al_at(pres, 3n)));
    const rawsMap = al_at(pres, 5n);
    const _sp = xalSavePlan(secret, planPath, mkey, al_at(meta, 5n), allX2s);
    return xalFinishBuildStaged(allX2s, null, rawsMap, meta, tTot0, scanNs, compNs, stageInfo);
  }
}

/** Ensure a bit-for-bit verified content-addressed compiler snapshot exists in the private 0700 cache-dir (mode 0700). */
/** @caps (!io !fs !try) */
function xalEnsureCachedCompilerSnap(cacheDir, compKey, compBytes) {
  const snap = xalPathJoin(cacheDir, ("_compiler_" + compKey + ".bin"));
  const st = xalLstatQuiet(snap);
  if ((al_truthy(st) &&
    ((nth(2n, st) & 61440n) === 32768n) &&
    (head(st) === al_len(compBytes)) &&
    (!((nth(2n, st) & 64n) === 0n)) &&
    al_truthy((() => {
      const existing = xalReadInput(snap);
      return (al_truthy(existing) ? al_equal(existing, compBytes) : null);
    })()))) {
    return snap;
  } else {
    const wr = xaTry(
      (() => {
        return xalAtomicWrite(compBytes, snap, 448n, "comp");
      })
    );
    if ((al_eq(al_at(wr, 0n), sym("ok")) && al_truthy(al_at(wr, 1n)))) {
      return snap;
    } else {
      return null;
    }
  }
}

/** Materialize the in-memory compiler bytes into a persistent content-addressed cache snapshot (or staging fallback) on plan miss, then run the build. */
/** @caps (!io !fs !exec !actors !try) */
function xalRunMissWithCompiler(userPaths, fstats, srcMap, mkey, planPath, manifestPath, outElf, compilerBin, compBytes, compKey, compilerLabel, secret, target, isA64, cacheDir, nw, bssSize, tTot0, tScan0, stageInfo, tcMode) {
  if ((!(compilerBin === null))) {
    return xalRunMissBuild(userPaths, fstats, srcMap, mkey, planPath, manifestPath, outElf, compilerBin, compBytes, compKey, compilerLabel, secret, target, isA64, cacheDir, nw, bssSize, tTot0, tScan0, stageInfo, tcMode);
  } else if ((compBytes === null)) {
    return xalFailStaged(stageInfo, "Cannot write the native compiler snapshot");
  } else {
    const cachedSnap = xalEnsureCachedCompilerSnap(cacheDir, compKey, compBytes);
    if (al_truthy(cachedSnap)) {
      return xalRunMissBuild(userPaths, fstats, srcMap, mkey, planPath, manifestPath, outElf, cachedSnap, compBytes, compKey, compilerLabel, secret, target, isA64, cacheDir, nw, bssSize, tTot0, tScan0, stageInfo, tcMode);
    } else {
      const [dir, err] = xalOutputStaging(outElf);
      if (al_truthy(err)) {
        return xalFailStaged(stageInfo, err);
      } else {
        const snapshot = xalPathJoin(dir, "compiler");
        const written = xaTry(
          (() => {
            return bytesWriteFile(compBytes, snapshot, 448n);
          })
        );
        if (al_eq(al_at(written, 0n), sym("ok"))) {
          const [stats, buildErr] = xalRunMissBuild(userPaths, fstats, srcMap, mkey, planPath, manifestPath, outElf, snapshot, compBytes, compKey, compilerLabel, secret, target, isA64, cacheDir, nw, bssSize, tTot0, tScan0, stageInfo, tcMode);
          xalRmTempDir(dir);
          return [stats, buildErr];
        } else {
          xalRmTempDir(dir);
          xalCleanupStageInfo(stageInfo);
          return [null, "Cannot write the native compiler snapshot"];
        }
      }
    }
  }
}

/** Run an incremental manifest build using a private compiler snapshot (lazy on plan hit), checking aliases, trying the XPL2 plan fast path, and linking. */
/** @param {string} manifestPath @param {string} outElf @param {readonly unknown[]} compiler @param {string} cacheDir @param {XalIntpair} wbPair @caps (!io !fs !exec !actors !try) */
function xalBuildManifestPrivate(manifestPath, outElf, compiler, cacheDir, wbPair) {
  const workers = head(wbPair);
  const bssSize = tail(wbPair);
  const tTot0 = sysTimeNs();
  const compilerBin = al_at(compiler, 0n);
  const compKey = al_at(compiler, 1n);
  const compilerLabel = al_at(compiler, 2n);
  const secret = al_at(compiler, 3n);
  const rawTarget = al_vec_get_or(compiler, 4n, "x86_64-linux");
  const keyPath = al_vec_get_or(compiler, 5n, null);
  const stagingDir = al_vec_get_or(compiler, 6n, null);
  const compBytes = al_vec_get_or(compiler, 7n, null);
  const stageInfo = al_vec_get_or(compiler, 8n, null);
  const preUpaths = al_vec_get_or(compiler, 9n, null);
  const tcMode = al_vec_get_or(compiler, 10n, "");
  const target = xalNormTarget((((rawTarget === null) || al_equal(rawTarget, "")) ? "x86_64-linux" : rawTarget));
  const isA64 = al_equal(target, "aarch64-linux");
  if ((target === null)) {
    return xalFailStaged(stageInfo, ("Invalid target (expected x86_64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim, or x86_64-pc-windows-msvc): " + rawTarget));
  } else if (((workers < 0n) || (workers > 64n))) {
    return xalFailStaged(stageInfo, "Invalid workers (must be 0..64)");
  } else if (((bssSize < 0n) || (bssSize > 268435456n))) {
    return xalFailStaged(stageInfo, "Invalid bss-size (must be 0..268435456)");
  } else if ((al_truthy(xalDbgModeP(tcMode)) &&
    (!(al_equal(target, "x86_64-linux") || al_equal(target, "aarch64-linux"))))) {
    return xalFailStaged(stageInfo, ("-g / --debug-prefix-map is only supported on Linux ELF64 targets (x86_64-linux, aarch64-linux), not " + target));
  } else if (al_equal(target, "aarch64-apple-darwin")) {
    return xalBuildMachoManifest(manifestPath, outElf, compiler, cacheDir, wbPair, tTot0);
  } else if ((al_equal(target, "aarch64-apple-ios") ||
    al_equal(target, "aarch64-apple-ios-sim") ||
    al_equal(target, "x86_64-pc-windows-msvc"))) {
    return xalBuildExtTargetManifest(target, manifestPath, outElf, compiler, cacheDir, wbPair, tTot0);
  } else if (al_truthy(xalDbgModeP(tcMode))) {
    return xalBuildLinuxDbgManifest(target, manifestPath, outElf, compiler, cacheDir, wbPair, tTot0);
  } else {
    return xalLetChain(
      xalFailStaged(stageInfo),
      (nw(((workers <= 0n) ? 4n : workers)))(
        tScan0(sysTimeNs()),
        planPath(xalPathJoin(cacheDir, xalPlanFileNameFor(target))),
        bindOk(calias(cerr), xalOutputCacheAlias(outElf, cacheDir, keyPath, planPath, stagingDir)),
        failIf(calias),
        (() => {
          const [userPaths, merr] = (al_truthy(preUpaths) ? [preUpaths, null] : xalReadManifest(manifestPath));
          return null;
        })(),
        (() => {
          const [alias, aliasErr] = (
          ((!al_truthy(merr)) && (preUpaths === null))
            ? xalOutputInputAlias(outElf, cons(compilerLabel, cons(manifestPath, userPaths)))
            : [null, null]
        );
          return null;
        })(),
        failIf(merr),
        failIf(aliasErr),
        failWhen(alias, ("XAO output aliases a build input: " + alias)),
        bindOk(fstats(srcMap, ferr), xalHashAllSourcesWithSrcs(userPaths, nw)),
        nUser(xalListLen(userPaths)),
        mkey(xalManifestKey(compKey, fstats)),
        (() => {
          const [planOk, pIncStd, pX2s, pRaws] = xalTryLoadPlanPar(secret, planPath, mkey, cacheDir, nw);
          return null;
        })()
      ),
      (
        al_truthy(planOk)
          ? (() => {
            const scanNs = al_wrap((sysTimeNs() - tScan0));
            const nAll = xalListLen(pX2s);
            const meta = [
              outElf,
              manifestPath,
              compilerLabel,
              cacheDir,
              nUser,
              pIncStd,
              nAll,
              0n,
              nUser,
              0n,
              true,
              true,
              nw,
              bssSize,
              secret
            ];
            return xalFinishBuildStaged(pX2s, pRaws, null, meta, tTot0, scanNs, 0n, stageInfo);
          })()
          : (() => {
            const dupErr = xalManifestDupErrWithSrcs(userPaths, nw, srcMap);
            if (stringp(dupErr)) {
              return xalFailStaged(stageInfo, dupErr);
            } else {
              return xalRunMissWithCompiler(userPaths, fstats, srcMap, mkey, planPath, manifestPath, outElf, compilerBin, compBytes, compKey, compilerLabel, secret, target, isA64, cacheDir, nw, bssSize, tTot0, tScan0, stageInfo, tcMode);
            }
          })()
      )
    );
  }
}

/** Module prefix of a qualified name (`m` of `m/f`), or "" for an unqualified name, as `xa-tr-name-mod` reads it. */
/** @param {string} nm @returns {string} */
function xalTgenModOf(nm) {
  const sl = xalXifLastSlash(nm, 0n, al_len(nm), -1n);
  if ((sl <= 0n)) {
    return "";
  } else {
    return al_sub(nm, 0n, sl);
  }
}

/** A published name: non-empty, lowercase, outside the reserved `__xat_` namespace. */
/** @returns {boolean} */
function xalTgenNameP(nm) {
  return (
    stringp(nm) &&
    (
      al_bool((al_len(nm) > 0n)) &&
      (al_equal(nm, stringDowncase(nm)) && al_bool((stringFind(nm, "__xat_", 0n) < 0n)))
    )
  );
}

/** An integer in `[lo, hi)`. */
/** @param {bigint} lo @param {bigint} hi @returns {boolean} */
function xalTgenIntInP(x, lo, hi) {
  return (numberp(x) && (al_bool((!f64p(x))) && (al_bool((x >= lo)) && al_bool((x < hi)))));
}

/** One generic header entry: a bare type or effect parameter, or a constrained `(a Trait ...)` list of symbols. */
/** @returns {boolean} */
function xalTgenTpP(x) {
  return (
    (symbolp(x) && (!(x === null)))
      ? true
      : (
        pairp(x)
          ? (al_truthy(xalXifProperListP(x)) ? (pairp(tail(x)) ? xalXifSymListP(x) : null) : null)
          : null
      )
  );
}

/** Every entry of a header tail is a valid generic parameter, and at least one (`seen`) carries a trait constraint. */
/** @param {boolean} seen @returns {boolean} */
function xalTgenTpsP(xs, seen) {
  if ((xs === null)) {
    return seen;
  } else if ((pairp(xs) && symbolp(head(xs)) && al_equal(stringDowncase(al_str(head(xs))), ":where"))) {
    return xalT15WhereP(tail(xs));
  } else if ((pairp(xs) && al_truthy(xalTgenTpP(head(xs))))) {
    return xalTgenTpsP(tail(xs), (al_truthy(seen) ? seen : pairp(head(xs))));
  } else {
    return null;
  }
}

/**
 * The template definition: a proper `def`/`def-`/`defun`/`defun-local` form defining exactly `nm` under a
 * constrained generic header, with a proper parameter list and a body.
 */
/** @param {string} nm @returns {boolean} */
function xalTgenDefP(f, nm) {
  return (
    pairp(f)
      ? (
        al_truthy(xalXifProperListP(f))
          ? (
            (xalListLen(f) >= 4n)
              ? (
                symbolp(head(f))
                  ? (
                    (!(head(f) === null))
                      ? (
                        al_truthy((() => {
                          const h = stringDowncase(al_str(head(f)));
                          return (
                            al_equal(h, "def") ||
                            (al_equal(h, "def-") || (al_equal(h, "defun") || al_equal(h, "defun-local")))
                          );
                        })())
                          ? (
                            al_truthy((() => {
                              const hdr = nth(1n, f);
                              return (
                                pairp(hdr)
                                  ? (
                                    al_truthy(xalXifProperListP(hdr))
                                      ? (
                                        symbolp(head(hdr))
                                          ? (
                                            (!(head(hdr) === null))
                                              ? (al_equal(stringDowncase(al_str(head(hdr))), nm) ? xalTgenTpsP(tail(hdr), null) : null)
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              );
                            })())
                              ? (al_truthy(xalXifProperListP(nth(2n, f))) ? xalTgenHasBodyP(tail(tail(tail(f)))) : null)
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
 * The link list: `("<fn>" <ar> <umask> <cmask> <pub> <stub>)` entries naming functions of the template's own module
 * (a top-level template links only public top-level functions), an arity below 4096, a non-negative fixnum unique
 * mask, a capability mask of defined bits (0..9) and a body-less `defun` stub of exactly that name and arity.
 */
/** @param {string} mod @returns {boolean} */
function xalTgenLinksP(ls, mod) {
  if ((ls === null)) {
    return true;
  } else if ((!pairp(ls))) {
    return null;
  } else {
    const e = head(ls);
    return (
      pairp(e)
        ? (
          al_truthy(xalXifProperListP(e))
            ? (
              (xalListLen(e) === 6n)
                ? (
                  al_truthy(xalTgenNameP(nth(0n, e)))
                    ? (
                      al_equal(xalTgenModOf(nth(0n, e)), mod)
                        ? (
                          al_truthy(xalTgenIntInP(nth(1n, e), 0n, 4096n))
                            ? (
                              numberp(nth(2n, e))
                                ? (
                                  (!(f64p(nth(2n, e))))
                                    ? (
                                      (nth(2n, e) >= 0n)
                                        ? (
                                          (nth(2n, e) <= 1152921504606846975n)
                                            ? (
                                              al_truthy(xalTgenIntInP(nth(3n, e), 0n, 1024n))
                                                ? (
                                                  ((nth(4n, e) === null) || al_eq(nth(4n, e), true))
                                                    ? (
                                                      ((!(al_equal(mod, ""))) || al_eq(nth(4n, e), true))
                                                        ? (
                                                          al_truthy(xalTgenStubP(nth(5n, e), nth(0n, e), nth(1n, e)))
                                                            ? xalTgenLinksP(tail(ls), mod)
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
  }
}

/** The tail of a stub after its parameters: an optional `-> <ret>`, an optional capability spec, then the `nil` body. */
/** @returns {boolean} */
function xalTgenStubTailP(xs) {
  const r1 = ((pairp(xs) && al_eq(head(xs), sym("->")) && pairp(tail(xs))) ? tail(tail(xs)) : xs);
  const r2 = ((pairp(r1) && pairp(tail(r1)) && al_truthy(xalTgenCapSpecP(head(r1)))) ? tail(r1) : r1);
  return (pairp(r2) && (al_bool((head(r2) === null)) && al_bool((tail(r2) === null))));
}

/** A capability spec: a `!cap` symbol or a non-empty proper list of them. */
/** @returns {boolean} */
function xalTgenCapSpecP(x) {
  return al_or(
    xalTgenBangP(x),
    () => (pairp(x) ? (al_truthy(xalXifProperListP(x)) ? xalTgenAllBangP(x) : null) : null)
  );
}

/** A non-nil symbol spelled with a leading `!`. */
/** @returns {boolean} */
function xalTgenBangP(x) {
  return (
    symbolp(x) &&
    (
      al_bool((!(x === null))) &&
      (al_bool((al_len(al_str(x)) > 1n)) && al_bool((al_at(al_str(x), 0n) === 33n)))
    )
  );
}

/** Every element of a proper list is a `!` symbol. */
/** @returns {boolean} */
function xalTgenAllBangP(xs) {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(xalTgenBangP(head(xs)))) {
    return xalTgenAllBangP(tail(xs));
  } else {
    return null;
  }
}

/** A template body follows the parameters, an optional `-> <ret>` and an optional capability spec. */
/** @returns {boolean} */
function xalTgenHasBodyP(xs) {
  const r1 = ((pairp(xs) && al_eq(head(xs), sym("->")) && pairp(tail(xs))) ? tail(tail(xs)) : xs);
  const r2 = ((pairp(r1) && pairp(tail(r1)) && al_truthy(xalTgenCapSpecP(head(r1)))) ? tail(r1) : r1);
  return pairp(r2);
}

/**
 * A link-list signature stub: `(defun <hdr> (<params>) [-> <ret>] [<caps>] nil)` defining exactly `nm` under a plain
 * or unconstrained generic header, with `ar` parameters and no `&rest` tail.
 */
/** @param {string} nm @param {bigint} ar @returns {boolean} */
function xalTgenStubP(st, nm, ar) {
  return (
    pairp(st)
      ? (
        al_truthy(xalXifProperListP(st))
          ? (
            al_eq(head(st), sym("defun"))
              ? (
                (xalListLen(st) >= 4n)
                  ? (
                    al_truthy(xalTgenStubTailP(tail(tail(tail(st)))))
                      ? (
                        al_truthy((() => {
                          const hdr = nth(1n, st);
                          return (
                            (symbolp(hdr) && (!(hdr === null)) && al_equal(stringDowncase(al_str(hdr)), nm))
                              ? true
                              : (
                                pairp(hdr)
                                  ? (
                                    al_truthy(xalXifProperListP(hdr))
                                      ? (
                                        symbolp(head(hdr))
                                          ? (
                                            (!(head(hdr) === null))
                                              ? (al_equal(stringDowncase(al_str(head(hdr))), nm) ? xalXifSymListP(tail(hdr)) : null)
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                          );
                        })())
                          ? (
                            al_truthy(xalXifProperListP(nth(2n, st)))
                              ? (
                                al_bool((!(al_truthy(xalTgenHasRestP(nth(2n, st)))))) &&
                                al_bool((xalXifParamCount(nth(2n, st), 0n) === ar))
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

/** Whether a parameter list carries an `&rest` marker. */
/** @returns {boolean} */
function xalTgenHasRestP(ps) {
  if ((!pairp(ps))) {
    return null;
  } else if ((symbolp(head(ps)) &&
    (!(head(ps) === null)) &&
    al_equal(stringDowncase(al_str(head(ps))), "&rest"))) {
    return true;
  } else {
    return xalTgenHasRestP(tail(ps));
  }
}

/** Validate one parsed `__xa_tgen_meta` record, mirroring `xa-tgx-valid-meta-p` in src/xa_comp_traits.aln. */
/** @returns {boolean} */
function xalTgenValidP(f) {
  return (
    pairp(f)
      ? (
        al_truthy(xalXifProperListP(f))
          ? (
            (xalListLen(f) === 6n)
              ? (
                al_truthy(xalTgenNameP(nth(1n, f)))
                  ? (
                    ((nth(2n, f) === null) || al_eq(nth(2n, f), true))
                      ? (
                        al_truthy(xalTgenDefP(nth(3n, f), nth(1n, f)))
                          ? (
                            al_truthy(xalTgenLinksP(nth(4n, f), xalTgenModOf(nth(1n, f))))
                              ? xalTgenFreesP(nth(5n, f))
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

/** The free-reference list: a proper list of published names. */
/** @returns {boolean} */
function xalTgenFreesP(xs) {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && al_truthy(xalTgenNameP(head(xs))))) {
    return xalTgenFreesP(tail(xs));
  } else {
    return null;
  }
}

/**
 * Parsed `__xa_tgen_meta` records among a list of pulled metadata texts, plus the import shape of the Wave-T18E
 * parameterized-impl and default-method records (`xal-xu-tgen-forms`), whose link and free lists work the same way.
 */
/** @param {XalStrlist} metas @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalTgenForms(metas, acc) {
  if ((metas === null)) {
    return acc;
  } else {
    return xalTgenForms(tail(metas), (
      al_truthy(stringEqAt(head(metas), 0n, "(__xa_tgen_meta"))
        ? (() => {
          const r = tryParseLisp(head(metas));
          if ((al_eq(al_at(r, 0n), sym("ok")) && pairp(al_at(r, 1n)))) {
            return cons(head(al_at(r, 1n)), acc);
          } else {
            return acc;
          }
        })()
        : xalXuTgenForms(head(metas), acc)
    ));
  }
}

/** Adds every string of a list to a set unless `self` (the caller's own definitions) holds it. */
/** @param {XalStrset} self @param {XalStrset} acc @returns {XalStrset} */
function xalTgenAddNames(xs, self, acc) {
  if ((!pairp(xs))) {
    return acc;
  } else if (self.has(head(xs))) {
    return xalTgenAddNames(tail(xs), self, acc);
  } else {
    return xalTgenAddNames(tail(xs), self, mapPut(acc, head(xs), true));
  }
}

/** Adds the link-list names of one record to a set unless `self` holds them. */
/** @param {XalStrset} self @param {XalStrset} acc @returns {XalStrset} */
function xalTgenAddLinks(ls, self, acc) {
  if ((!pairp(ls))) {
    return acc;
  } else if (self.has(nth(0n, head(ls)))) {
    return xalTgenAddLinks(tail(ls), self, acc);
  } else {
    return xalTgenAddLinks(tail(ls), self, mapPut(acc, nth(0n, head(ls)), true));
  }
}

/**
 * The candidate references the imported templates of a record list add to a caller: each record's free
 * references and linked functions, never a name the caller defines itself (a caller definition must not be
 * overridden by an extern, and one that collides with a template reference is refused by the caller's compile).
 */
/** @param {readonly unknown[]} fs @param {XalStrset} self @param {XalStrset} acc @returns {XalStrset} */
function xalTgenTokens(fs, self, acc) {
  if ((fs === null)) {
    return acc;
  } else {
    return xalTgenTokens(tail(fs), self, xalTgenAddLinks(nth(4n, head(fs)), self, xalTgenAddNames(nth(5n, head(fs)), self, acc)));
  }
}

/** Extern entry value of one link-list entry, in the `xal-ext-sig-val` shape. */
/** @returns {unknown} */
function xalTgenExtVal(e) {
  const ar = nth(1n, e);
  const um = nth(2n, e);
  const cm = nth(3n, e);
  if ((cm > 0n)) {
    return cons(ar, cons(um, cm));
  } else if ((um > 0n)) {
    return cons(ar, um);
  } else {
    return ar;
  }
}

/** Map of the externs the link lists of a record list declare, `name -> extern value`. */
/** @param {readonly unknown[]} fs @param {ReadonlyMap<string, unknown>} acc @returns {ReadonlyMap<string, unknown>} */
function xalTgenLinkMap(fs, acc) {
  if ((fs === null)) {
    return acc;
  } else {
    return xalTgenLinkMap(tail(fs), xalTgenLinkMapOne(nth(4n, head(fs)), acc));
  }
}

/** Adds one record's link-list entries to an extern map. */
/** @param {ReadonlyMap<string, unknown>} acc @returns {ReadonlyMap<string, unknown>} */
function xalTgenLinkMapOne(ls, acc) {
  if ((!pairp(ls))) {
    return acc;
  } else {
    return xalTgenLinkMapOne(tail(ls), mapPut(acc, nth(0n, head(ls)), xalTgenExtVal(head(ls))));
  }
}

/**
 * Pull closure of a unit's imported templates: their symbols are scanned like the unit's own candidate references,
 * pulling the sibling units and signatures they name, until no new symbol appears (bounded, since each round only
 * grows `toks`). Returns (vec mods sigs toks forms).
 */
/** @param {bigint} self @param {readonly unknown[]} ictx @param {XalStrset} toks @param {bigint} rounds @param {XalStrset} own @returns {readonly unknown[]} */
function xalTgenExtend(self, ictx, mods, sigs, toks, rounds, own) {
  const fs = xalTgenForms(xalXifModsMetas(xalXifSortFx(mapKeys(mods)), al_at(ictx, 0n), null), null);
  const ntoks = xalTgenTokens(fs, own, toks);
  if (((fs === null) || (al_len(ntoks) === al_len(toks)) || (rounds > 64n))) {
    return [mods, sigs, ntoks, fs];
  } else {
    const bin = xalXifNamesBin(xalSortStrList(mapKeys(ntoks)), null);
    const r = xalXifScanCands(bin, 0n, al_len(bin), self, ictx, mods, sigs);
    const seed = xalXifClosureSeed(
      mapKeys(al_at(r, 1n)),
      al_at(ictx, 2n),
      mapKeys(al_at(r, 0n)),
      al_at(ictx, 0n),
      null
    );
    const m2 = xalXifMetaClosure(seed, self, ictx, al_at(r, 0n));
    return xalTgenExtend(self, ictx, m2, al_at(r, 1n), ntoks, al_wrap((rounds + 1n)), own);
  }
}

/**
 * Adds the names of a packed `[u32 len, name]*` table to a set: applied to a unit's XSG8 pruned references, the
 * names it both references and defines itself (public, `def-` and module members alike).
 */
/** @param {string} bin @param {bigint} pos @param {bigint} n @returns {XalStrset} */
function xalTgenBinNames(bin, pos, n, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const [nm, np] = xalReadStrAt(bin, pos);
    return xalTgenBinNames(bin, np, n, mapPut(acc, nm, true));
  }
}

/** Adds the extern entries of a template link map that a unit's externs alist does not already carry. */
/** @param {readonly XalStranypair[]} exts @param {ReadonlyMap<string, unknown>} lm @returns {readonly XalStranypair[]} */
function xalTgenAddExterns(exts, lm) {
  if ((al_len(lm) === 0n)) {
    return exts;
  } else {
    const have = xalTgenExtNames(exts, new Map());
    return xalTgenAddExternsLoop(mapKeys(lm), lm, have, exts);
  }
}

/** The names of an externs alist. */
/** @param {readonly XalStranypair[]} exts @param {XalStrset} acc @returns {XalStrset} */
function xalTgenExtNames(exts, acc) {
  if ((exts === null)) {
    return acc;
  } else {
    return xalTgenExtNames(tail(exts), mapPut(acc, head(head(exts)), true));
  }
}

/** Appends every link-map entry whose name `have` lacks. */
/** @param {XalStrlist} ks @param {ReadonlyMap<string, unknown>} lm @param {XalStrset} have @param {readonly XalStranypair[]} acc @returns {readonly XalStranypair[]} */
function xalTgenAddExternsLoop(ks, lm, have, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    return xalTgenAddExternsLoop(tail(ks), lm, have, (have.has(head(ks)) ? acc : cons(cons(head(ks), (lm.get(head(ks)) ?? null)), acc)));
  }
}

/**
 * A COMDAT symbol: the function or closure symbol of a compiler-generated `__xat_` definition (a template instance
 * or impl helper). No source definition can spell such a name (compiler and linker reject it), and every unit derives
 * it identically from one published template and the manifest's single impl per `(trait, type)`.
 */
/** @param {string} sym_2 @returns {boolean} */
function xalComdatSymP(sym_2) {
  return (
    al_truthy(al_or(stringEqAt(sym_2, 0n, "xfn:"), () => stringEqAt(sym_2, 0n, "xclo:")))
      ? al_bool((stringFind(sym_2, "__xat_", 0n) >= 0n))
      : null
  );
}

/** Lowercase function name a `xfn:` / `xclo:` symbol carries (the CAP_EXPORT / UNIQ_EXPORT key). */
/** @param {string} sym_2 @returns {string} */
function xalDupSymFn(sym_2) {
  return stringDowncase(al_sub(sym_2, (al_truthy(stringEqAt(sym_2, 0n, "xfn:")) ? 4n : 5n), al_len(sym_2)));
}

/** Two definers of one COMDAT symbol must export the same capability, uniqueness and (Wave-T18) borrow masks for it. */
/** @param {string} sym_2 @param {readonly unknown[]} a @param {readonly unknown[]} b @returns {boolean} */
function xalComdatAgreeP(sym_2, a, b) {
  const fn = xalDupSymFn(sym_2);
  return (
    al_truthy(xalT18cComdatBorAgreeP(fn, a, b))
      ? (
        al_equal(((xalUnpackU64Map(al_at(a, 18n))).get(fn) ?? null), ((xalUnpackU64Map(al_at(b, 18n))).get(fn) ?? null)) &&
        al_equal(((xalUnpackU64Map(al_at(a, 16n))).get(fn) ?? null), ((xalUnpackU64Map(al_at(b, 16n))).get(fn) ?? null))
      )
      : null
  );
}

/**
 * Wave-T15 (Section 3.6): two definers of one COMDAT symbol fold only when both record a generated-body identity
 * for it and the identities are equal; a missing or differing identity is a link error, never a fold. The compiler
 * records the identity as the `__xat_gid:<fn>` entry of the object's CAP_EXPORT table (`xa-trmp-fmt-gen-idents`),
 * a name no function can take, so every object format and cache path carries it unchanged.
 */
/** @param {string} sym_2 @param {readonly unknown[]} a @param {readonly unknown[]} b @returns {boolean} */
function xalComdatIdentP(sym_2, a, b) {
  const k = ("__xat_gid:" + xalDupSymFn(sym_2));
  const ia = ((xalUnpackU64Map(al_at(a, 18n))).get(k) ?? null);
  const ib = ((xalUnpackU64Map(al_at(b, 18n))).get(k) ?? null);
  return (al_bool((!(ia === null))) && (al_bool((!(ib === null))) && al_equal(ia, ib)));
}

/** Checks one packed `[u32 off, u32 slen, sym]*` definition table of user object `idx` against the owners seen so far. */
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {bigint} idx @param {readonly unknown[]} obj @param {XalIntmap} owners @param {XalIdxvecmap} objs @returns {readonly unknown[]} */
function xalDupSymsBin(bin, pos, n, idx, obj, owners, objs) {
  if ((pos >= n)) {
    return [owners, null];
  } else {
    const slen = xalReadU32At(bin, al_wrap((pos + 4n)));
    const s0 = al_wrap((pos + 8n));
    const sym_2 = xalReadSliceAt(bin, s0, slen, "def sym");
    const prev = (
      (al_truthy(stringEqAt(sym_2, 0n, "xfn:")) || al_truthy(stringEqAt(sym_2, 0n, "xclo:")))
        ? (owners.get(sym_2) ?? null)
        : null
    );
    if (((prev === null) || (prev === idx))) {
      return xalDupSymsBin(bin, al_wrap((s0 + slen)), n, idx, obj, (
        (al_truthy(stringEqAt(sym_2, 0n, "xfn:")) || al_truthy(stringEqAt(sym_2, 0n, "xclo:")))
          ? mapPut(owners, sym_2, idx)
          : owners
      ), objs);
    } else if ((!al_truthy(xalComdatSymP(sym_2)))) {
      return [
        owners,
        ("Link error: symbol " + sym_2 + " is defined by both units " + al_at((objs.get(prev) ?? null), 0n) + " and " + al_at(obj, 0n))
      ];
    } else if ((!(al_truthy(xalComdatAgreeP(sym_2, (objs.get(prev) ?? null), obj))))) {
      return [
        owners,
        ("Link error: template instance " + sym_2 + " has different capability or uniqueness exports in units " + al_at((objs.get(prev) ?? null), 0n) + " and " + al_at(obj, 0n))
      ];
    } else if ((!(al_truthy(xalComdatIdentP(sym_2, (objs.get(prev) ?? null), obj))))) {
      return [
        owners,
        ("Link error: generated symbol " + sym_2 + " differs between " + al_at((objs.get(prev) ?? null), 0n) + " and " + al_at(obj, 0n))
      ];
    } else {
      return xalDupSymsBin(bin, al_wrap((s0 + slen)), n, idx, obj, owners, objs);
    }
  }
}

/** Walks every user object's global text and deferred closure definitions in manifest order (`xal-check-dup-syms`). */
/** @param {readonly XalIdxobjpair[]} iobjs @param {XalIntmap} owners @param {XalIdxvecmap} objs @returns {unknown} */
function xalDupSymsLoop(iobjs, owners, objs) {
  if ((iobjs === null)) {
    return null;
  } else {
    const idx = head(head(iobjs));
    const obj = tail(head(iobjs));
    if ((al_truthy(al_at(obj, 2n)) || (!(al_truthy(xalObjHasLocalPfx(al_at(obj, 0n))))))) {
      return xalDupSymsLoop(tail(iobjs), owners, objs);
    } else {
      const objs1 = mapPut(objs, idx, obj);
      const r1 = xalDupSymsBin(al_at(obj, 7n), 0n, al_len(al_at(obj, 7n)), idx, obj, owners, objs1);
      const r2 = (
        al_truthy(al_at(r1, 1n))
          ? r1
          : xalDupSymsBin(al_at(obj, 15n), 0n, al_len(al_at(obj, 15n)), idx, obj, al_at(r1, 0n), objs1)
      );
      if (al_truthy(al_at(r2, 1n))) {
        return al_at(r2, 1n);
      } else {
        return xalDupSymsLoop(tail(iobjs), al_at(r2, 0n), objs1);
      }
    }
  }
}

/**
 * Rejects a function or closure symbol two user units both define, except a COMDAT `__xat_` duplicate whose
 * exports agree; the layout passes then keep its first definition (`xal-reg-defs-loop`, `xal-scan-xclo-defs-loop`).
 * Returns an error string or nil.
 */
/** @param {readonly XalIdxobjpair[]} iobjs @returns {unknown} */
function xalCheckDupSyms(iobjs) {
  return xalDupSymsLoop(iobjs, new Map(), new Map());
}

/** Capability mask of an `S` stub's trailing capability spec (the form before its `nil` body), or 0. */
/** @returns {bigint} */
function xalStubCapMask(stub) {
  const n = (al_truthy(xalXifProperListP(stub)) ? xalListLen(stub) : 0n);
  const c = ((n >= 5n) ? nth(al_wrap((n - 2n)), stub) : null);
  if (al_truthy(xalTgenBangP(c))) {
    return xalCapTokMask(stringDowncase(al_str(c)));
  } else if ((pairp(c) && al_truthy(xalTgenCapSpecP(c)))) {
    return xalStubCapListMask(c, 0n);
  } else {
    return 0n;
  }
}

/** Sum of the masks of a list of `!cap` symbols. */
/** @param {bigint} acc @returns {bigint} */
function xalStubCapListMask(cs, acc) {
  if ((cs === null)) {
    return acc;
  } else {
    return xalStubCapListMask(tail(cs), (acc | xalCapTokMask(stringDowncase(al_str(head(cs))))));
  }
}

/**
 * Seeds the capability masks of the Wave-T9C impl helpers (`__xat_impl_*`) from their `S` stubs. No source scan sees a
 * lowered impl name, so without this a caller's extern for an effectful impl method carries mask 0 and either fails
 * the link-time CAP_EXPORT equality or misses the caller's compile-time capability check.
 */
/** @param {XalStrlist} names @param {XalVecmap} smap @param {XalIntmap} cmap @returns {XalIntmap} */
function xalXifSeedImplCaps(names, smap, cmap) {
  if ((names === null)) {
    return cmap;
  } else {
    const nm = head(names);
    return xalXifSeedImplCaps(tail(names), smap, (
      (al_truthy(stringEqAt(nm, 0n, "__xat_impl_")) && (!cmap.has(nm)))
        ? (() => {
          const r = tryParseLisp(al_at((smap.get(nm) ?? null), 2n));
          const st = ((al_eq(al_at(r, 0n), sym("ok")) && pairp(al_at(r, 1n))) ? head(al_at(r, 1n)) : null);
          const cm = ((st === null) ? 0n : xalStubCapMask(st));
          if ((cm > 0n)) {
            return mapPut(cmap, nm, cm);
          } else {
            return cmap;
          }
        })()
        : cmap
    ));
  }
}

/**
 * Stdlib-override set `acc` plus every XIF1 signature name that user units `i..n-1` publish over a stdlib export. A
 * generated struct, ADT or newtype helper (`get-or` of `(newtype Get i64 or)`) overrides the stdlib function at link
 * time like a top-level `def`, but only the `def` reaches the source scan's override set.
 */
/** @param {bigint} i @param {bigint} n @param {XalIdxvecmap} imap @param {XalIntmap} std @param {XalStrset} acc @returns {XalStrset} */
function xalSigStdlibOverrides(i, n, imap, std, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    return xalSigStdlibOverrides(al_wrap((i + 1n)), n, imap, std, xalSigOverridesOf(al_at((imap.get(i) ?? null), 2n), std, acc));
  }
}

/** One unit's signature loop of `xal-sig-stdlib-overrides`. */
/** @param {XalVeclist} sigs @param {XalIntmap} std @param {XalStrset} acc @returns {XalStrset} */
function xalSigOverridesOf(sigs, std, acc) {
  if ((sigs === null)) {
    return acc;
  } else {
    const low = stringDowncase(al_at(head(sigs), 0n));
    return xalSigOverridesOf(tail(sigs), std, (std.has(low) ? mapPut(acc, low, true) : acc));
  }
}

/**
 * Gives each signature of `smap` that overrides a stdlib function without a scanned `def` (in `ovr`, not in `sovr`) its
 * own arity and drops the stdlib's unique, capability and borrow masks, as `xal-merge-top-ord-bin` does for a `def`,
 * so a caller's extern for such a helper is checked against the helper it links to, not the stdlib function.
 */
/** @param {XalStrlist} names @param {XalVecmap} smap @param {XalStrset} ovr @param {XalStrset} sovr @param {XalIntmap} gmap @param {XalIntmap} umap @param {XalIntmap} cmap */
function xalSigOverrideSigs(names, smap, ovr, sovr, gmap, umap, cmap) {
  if ((names === null)) {
    return [gmap, umap, cmap];
  } else {
    const nm = head(names);
    const low = stringDowncase(nm);
    if ((ovr.has(low) && (!sovr.has(low)))) {
      return xalSigOverrideSigs(tail(names), smap, ovr, sovr, mapPut(gmap, nm, al_at((smap.get(nm) ?? null), 1n)), (umap.has(nm) ? mapDel(umap, nm) : umap), xalT18cDelBor((cmap.has(nm) ? mapDel(cmap, nm) : cmap), nm));
    } else {
      return xalSigOverrideSigs(tail(names), smap, ovr, sovr, gmap, umap, cmap);
    }
  }
}

/** Read an unsigned 16-bit little-endian integer at byte offset `off` in `bs`. */
// local
/** @param {string} bs @param {bigint} off @returns {bigint} */
function xalCoffU16le(bs, off) {
  return (al_at(bs, off) | al_wrap((al_at(bs, al_wrap((off + 1n))) << 8n)));
}

/** Read an unsigned 32-bit little-endian integer at byte offset `off` in `bs`. */
// local
/** @param {string} bs @param {bigint} off @returns {bigint} */
function xalCoffU32le(bs, off) {
  return ((al_at(bs, off) | al_wrap((al_at(bs, al_wrap((off + 1n))) << 8n))) | (al_wrap((al_at(bs, al_wrap((off + 2n))) << 16n)) | al_wrap((al_at(bs, al_wrap((off + 3n))) << 24n))));
}

/** Encode an unsigned 32-bit big-endian integer as a 4-byte binary string for COFF `.lib` linker member `/`. */
// local
/** @param {bigint} v @returns {string} */
function xalCoffU32be(v) {
  return xalBytesOf([((v >> 24n) & 255n), ((v >> 16n) & 255n), ((v >> 8n) & 255n), (v & 255n)]);
}

/** Validate a Win64 x86-64 COFF `.obj` header (`IMAGE_FILE_MACHINE_AMD64 == 0x8664` and in-bounds symbol table). */
// local
/** @param {string} bs @returns {boolean} */
function xalCoffX64ValidP(bs) {
  const n = al_len(bs);
  if ((n < 20n)) {
    return null;
  } else {
    const mach = xalCoffU16le(bs, 0n);
    const symOff = xalCoffU32le(bs, 8n);
    const nsyms = xalCoffU32le(bs, 12n);
    return (
      al_bool((mach === 34404n)) &&
      (
        al_bool((symOff === 0n)) ||
        (al_bool((symOff >= 20n)) && al_bool((al_wrap((symOff + al_wrap((nsyms * 18n)))) <= n)))
      )
    );
  }
}

/** Scan up to `lim` bytes in `bs` starting at `i` for a NUL terminator. */
// local
/** @param {string} bs @param {bigint} i @param {bigint} lim @returns {bigint} */
function xalCoffNulEnd(bs, i, lim) {
  if (((i >= lim) || (al_at(bs, i) === 0n))) {
    return i;
  } else {
    return xalCoffNulEnd(bs, al_wrap((i + 1n)), lim);
  }
}

/** Decode a COFF symbol name at `pos` (8-byte inline short name or `strtab-off + offset` long name). */
// local
/** @param {string} bs @param {bigint} pos @param {bigint} strtabOff @param {bigint} n @returns {string} */
function xalCoffSymName(bs, pos, strtabOff, n) {
  if ((xalCoffU32le(bs, pos) === 0n)) {
    const soff = al_wrap((strtabOff + xalCoffU32le(bs, al_wrap((pos + 4n)))));
    if (((soff < strtabOff) || (soff >= n))) {
      return "";
    } else {
      return al_sub(bs, soff, xalCoffNulEnd(bs, soff, n));
    }
  } else {
    return al_sub(bs, pos, xalCoffNulEnd(bs, pos, al_wrap((pos + 8n))));
  }
}

/** Collect all defined external symbol names (`SectionNumber > 0`, `StorageClass == 2`) from a COFF `.obj`. */
// local
/** @param {string} bs @param {bigint} symOff @param {bigint} nsyms @param {bigint} strtabOff @param {bigint} n @param {bigint} idx @param {XalStrlist} acc @returns {XalStrlist} */
function xalCoffExtSymsLoop(bs, symOff, nsyms, strtabOff, n, idx, acc) {
  if ((idx >= nsyms)) {
    return reverse(acc);
  } else {
    const pos = al_wrap((symOff + al_wrap((idx * 18n))));
    const sec = xalCoffU16le(bs, al_wrap((pos + 12n)));
    const sclass = al_at(bs, al_wrap((pos + 16n)));
    const naux = al_at(bs, al_wrap((pos + 17n)));
    const nextIdx = al_wrap((idx + al_wrap((1n + naux))));
    if (((sec > 0n) && (sec < 32768n) && (sclass === 2n))) {
      const nm = xalCoffSymName(bs, pos, strtabOff, n);
      return xalCoffExtSymsLoop(bs, symOff, nsyms, strtabOff, n, nextIdx, ((al_len(nm) > 0n) ? cons(nm, acc) : acc));
    } else {
      return xalCoffExtSymsLoop(bs, symOff, nsyms, strtabOff, n, nextIdx, acc);
    }
  }
}

/** Right-pad `s` with ASCII spaces to exact width `w` (truncating if longer) for `ar` headers. */
// local
/** @param {string} s @param {bigint} w @param {XalStrlist} acc @returns {string} */
function xalCoffSpPad(s, w, acc) {
  const n = al_len(s);
  if ((n >= w)) {
    return al_sub(s, 0n, w);
  } else if ((al_wrap((n + xalListLen(acc))) === w)) {
    return (s + bytesConcat(acc));
  } else {
    return xalCoffSpPad(s, w, cons(" ", acc));
  }
}

/** Format a 60-byte standard `ar` member header for COFF `.lib` archives. */
// local
/** @param {string} name @param {bigint} sz @param {string} mode @returns {string} */
function xalCoffArHdr(name, sz, mode) {
  return (xalCoffSpPad(name, 16n, null) + "0           " + "0     " + "0     " + xalCoffSpPad(mode, 8n, null) + xalCoffSpPad(al_str(sz), 10n, null) + "`\n");
}

/** Repeat `u32be(off)` `cnt` times for the COFF `.lib` first-linker member offset table. */
// local
/** @param {string} offB @param {bigint} cnt @param {XalStrlist} acc @returns {string} */
function xalCoffRepOff(offB, cnt, acc) {
  if ((cnt <= 0n)) {
    return bytesConcat(acc);
  } else {
    return xalCoffRepOff(offB, al_wrap((cnt - 1n)), cons(offB, acc));
  }
}

/** Concatenate `syms` as NUL-terminated strings for the COFF `.lib` first-linker member string table. */
// local
/** @param {XalStrlist} syms @param {XalStrlist} acc @returns {string} */
function xalCoffNulJoin(syms, acc) {
  if ((syms === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xalCoffNulJoin(tail(syms), cons(bytesByte(0n), cons(head(syms), acc)));
  }
}

/** Pack a single Win64 COFF `.obj` into a standard COFF `.lib` archive (`!<arch>\n` + `/` linker member + `<name>/`). */
// local
/** @param {string} memberName @param {string} objBytes @returns {string} */
function xalCoffLibPack(memberName, objBytes) {
  const n = al_len(objBytes);
  const symOff = xalCoffU32le(objBytes, 8n);
  const nsyms = xalCoffU32le(objBytes, 12n);
  const strtabOff = al_wrap((symOff + al_wrap((nsyms * 18n))));
  const syms = (
    ((symOff > 0n) && (nsyms > 0n))
      ? xalCoffExtSymsLoop(objBytes, symOff, nsyms, strtabOff, n, 0n, null)
      : null
  );
  const cnt = xalListLen(syms);
  const strTbl = xalCoffNulJoin(syms, null);
  const tocLen = al_wrap((4n + al_wrap((al_wrap((cnt * 4n)) + al_len(strTbl)))));
  const tocPad = (((tocLen & 1n) === 1n) ? "\n" : "");
  const memOff = al_wrap((68n + al_wrap((tocLen + al_len(tocPad)))));
  const tocBody = (xalCoffU32be(cnt) + xalCoffRepOff(xalCoffU32be(memOff), cnt, null) + strTbl);
  const objPad = (((n & 1n) === 1n) ? "\n" : "");
  return bytesConcat(
    [
      "!<arch>\n",
      xalCoffArHdr("/", tocLen, "0"),
      tocBody,
      tocPad,
      xalCoffArHdr((memberName + "/"), n, "100644"),
      objBytes,
      objPad
    ]
  );
}

/** Build `xa-compile-air-obj-cli` argv for iOS (`--lib` enforced), iOS-Sim (`--lib`), or Win64 COFF targets. */
// local
/** @param {string} compBin @param {string} target @param {string} tcMode @param {string} inFlag @param {string} inVal @param {string} outObj @returns {XalStrlist} */
function xalExtObjArgv(compBin, target, tcMode, inFlag, inVal, outObj) {
  const isIos = (al_equal(target, "aarch64-apple-ios") || al_equal(target, "aarch64-apple-ios-sim"));
  const b0 = append(
    [compBin, "--call", "xa-compile-air-obj-cli", "--", "--target", target],
    (al_truthy(isIos) ? ["--lib", "--out-obj", outObj] : ["--out-obj", outObj])
  );
  const b1 = (al_truthy(xalO2ModeP(tcMode)) ? append(b0, ["-O2"]) : append(b0, ["-O1"]));
  const b2 = ((stringFind(tcMode, "strict", 0n) >= 0n) ? append(b1, ["--strict-types"]) : ((stringFind(tcMode, "notc", 0n) >= 0n) ? append(b1, ["--no-typecheck"]) : b1));
  const b3 = ((stringFind(tcMode, "verify-ir", 0n) >= 0n) ? append(b2, ["--verify-ir"]) : b2);
  const b4 = ((stringFind(tcMode, "+fp-contract=fast", 0n) >= 0n) ? append(b3, ["--fp-contract=fast"]) : b3);
  const lse = (al_truthy(isIos) ? xalA64LseDdFlag(tcMode) : null);
  const dp = (al_truthy(isIos) ? xalA64DpDdFlag(tcMode) : null);
  const b5 = (al_truthy(lse) ? append(b4, [lse]) : b4);
  const b6 = (al_truthy(dp) ? append(b5, [dp]) : b5);
  return append(b6, [inFlag, inVal]);
}

/**
 * Compile or reuse the cached iOS Mach-O `.o` or Win64 COFF `.obj` using the verified compiler snapshot and
 * TOCTOU-free staged source copies, with key-bound SHA-256 verification and mode-0600 atomic cache publication.
 */
// local
/** @param {string} target @param {readonly bigint[]} topoIdxs @param {readonly unknown[]} fvec @param {XalStrlist} ordHashes @param {unknown} srcMap @param {readonly unknown[]} compiler @param {string} tcMode @param {string} cacheDir @caps (!io !fs !exec !try) */
function xalExtEnsureObj(target, topoIdxs, fvec, ordHashes, srcMap, compiler, tcMode, cacheDir) {
  const isWin = al_equal(target, "x86_64-pc-windows-msvc");
  const compKey = al_at(compiler, 1n);
  const okey = xalHash16Multi(cons("ext-obj-v1", cons(compKey, cons(target, cons(tcMode, ordHashes)))));
  const pfx = (al_truthy(isWin) ? "coff_" : "ios_");
  const ext = (al_truthy(isWin) ? ".obj" : ".o");
  const dom = (al_truthy(isWin) ? "COFF-OBJ-V1\n" : "IOS-OBJ-V1\n");
  const objPath = xalPathJoin(cacheDir, (pfx + okey + ext));
  const shaPath = xalPathJoin(cacheDir, (pfx + okey + ".sha256"));
  const cObj = xalReadInput(objPath);
  const cSha = xalReadInput(shaPath);
  const validC = (stringp(cObj) ? (al_truthy(isWin) ? xalCoffX64ValidP(cObj) : xalMachoArm64ValidP(cObj)) : null);
  const hitP = (
    al_truthy(validC)
      ? (stringp(cSha) && al_equal(xalSha256Hex((dom + okey + "\n" + cObj)), cSha))
      : null
  );
  if (al_truthy(hitP)) {
    return [objPath, cObj, true, null];
  } else {
    const snap0 = al_at(compiler, 0n);
    const compBytes = al_vec_get_or(compiler, 7n, null);
    const compBin = ((stringp(snap0) && (al_len(snap0) > 0n)) ? snap0 : (stringp(compBytes) ? xalEnsureCachedCompilerSnap(cacheDir, compKey, compBytes) : null));
    if ((compBin === null)) {
      return [null, null, null, ("Cannot materialize private compiler snapshot for " + target + " build")];
    } else {
      const tmpTag = al_str(sysTimeNs());
      const stageDir = (objPath + ".src." + tmpTag);
      if ((!al_truthy(sysMkdir(stageDir)))) {
        return [null, null, null, ("Cannot create private source staging directory: " + stageDir)];
      } else {
        const [stagedPaths, serr] = xalMachoStageSrcs(topoIdxs, fvec, srcMap, stageDir, 0n, null);
        if (al_truthy(serr)) {
          xalMachoUnlinkList(stagedPaths);
          xalRmEmptyStage(stageDir);
          return [null, null, null, serr];
        } else {
          const tmpObj = (objPath + ".tmp." + tmpTag);
          const singleP = (pairp(stagedPaths) && al_bool((tail(stagedPaths) === null)));
          const tmpMan = (al_truthy(singleP) ? null : (objPath + ".man." + tmpTag));
          const _wm = (
            al_truthy(tmpMan)
              ? bytesWriteFile(bytesConcat(xalMachoManLines(stagedPaths, null)), tmpMan, 384n)
              : null
          );
          const argv = xalExtObjArgv(compBin, target, tcMode, (al_truthy(tmpMan) ? "--aln-manifest" : "--file"), (al_truthy(tmpMan) ? tmpMan : head(stagedPaths)), tmpObj);
          const ex = sysExec(argv, "");
          if (al_truthy(tmpMan)) {
            sysUnlink(tmpMan);
          }
          xalMachoUnlinkList(stagedPaths);
          xalRmEmptyStage(stageDir);
          if ((!(head(ex) === 0n))) {
            sysUnlink(tmpObj);
            return [null, null, null, (target + " object compile failed: " + nth(2n, ex) + head(tail(ex)))];
          } else {
            const bs = xalReadInput(tmpObj);
            if ((!(stringp(bs) && al_truthy((al_truthy(isWin) ? xalCoffX64ValidP(bs) : xalMachoArm64ValidP(bs)))))) {
              sysUnlink(tmpObj);
              return [null, null, null, ("Invalid object emitted for " + target)];
            } else {
              const dig = xalSha256Hex((dom + okey + "\n" + bs));
              const tmpSha = (shaPath + ".tmp." + tmpTag);
              const chOk = al_bool((head(sysExec(["/bin/chmod", "0600", tmpObj], "")) === 0n));
              const pubOk = (
                al_truthy(chOk)
                  ? (
                    al_truthy(bytesWriteFile(dig, tmpSha, 384n))
                      ? (al_truthy(sysRename(tmpObj, objPath)) ? sysRename(tmpSha, shaPath) : null)
                      : null
                  )
                  : null
              );
              if (al_truthy(pubOk)) {
                return [objPath, bs, null, null];
              } else {
                xaTry(
                  (() => {
                    return sysUnlink(tmpObj);
                  })
                );
                xaTry(
                  (() => {
                    return sysUnlink(tmpSha);
                  })
                );
                return [null, null, null, ("Cannot publish cached object: " + objPath)];
              }
            }
          }
        }
      }
    }
  }
}

/** Build deterministic JSON link plan sidecar for iOS, iOS-Sim, or Win64 cached static libraries. */
// local
/** @param {string} target @param {string} outPath @param {string} objPath @param {bigint} parseHits @param {bigint} parseMisses @param {boolean} objHit @returns {string} */
function xalExtLinkPlanJson(target, outPath, objPath, parseHits, parseMisses, objHit) {
  const cmd = (al_equal(target, "aarch64-apple-ios") ? ["clang", "-arch", "arm64", "-mios-version-min=17.0", "-Wl,-dead_strip", outPath] : (al_equal(target, "aarch64-apple-ios-sim") ? ["clang", "-arch", "arm64", "-mios-simulator-version-min=17.0", "-Wl,-dead_strip", outPath] : [
    "lld-link",
    "/nologo",
    "/subsystem:console",
    outPath,
    "kernel32.lib",
    "ws2_32.lib",
    "bcrypt.lib",
    "libcmt.lib"
  ]));
  return bytesConcat(
    [
      "{\n",
      "  \"target\": ",
      xalJsonStr(target),
      ",\n",
      "  \"archive\": ",
      xalJsonStr(outPath),
      ",\n",
      "  \"object\": ",
      xalJsonStr(objPath),
      ",\n",
      "  \"link_cmd\": ",
      xalMachoJsonArr(cmd, null),
      ",\n",
      "  \"mod_parse_hits\": ",
      al_str(parseHits),
      ",\n",
      "  \"mod_parse_misses\": ",
      al_str(parseMisses),
      ",\n",
      "  \"obj_hit\": ",
      (al_truthy(objHit) ? "true" : "false"),
      "\n",
      "}\n"
    ]
  );
}

/**
 * Incremental cached static-library builder for `aarch64-apple-ios`, `aarch64-apple-ios-sim`, and `x86_64-pc-windows-msvc`.
 * Emits an 8-byte aligned Apple/BSD `__.SYMDEF SORTED` `.a` (iOS/iOS-sim, `--lib`) or standard COFF `.lib` (Win64).
 */
/** @param {string} target @param {string} manifestPath @param {string} outPath @param {readonly unknown[]} compiler @param {string} cacheDir @param {XalIntpair} wbPair @param {bigint} tTot0 @caps (!io !fs !exec !actors !try) */
function xalBuildExtTargetManifest(target, manifestPath, outPath, compiler, cacheDir, wbPair, tTot0) {
  const nw = ((head(wbPair) <= 0n) ? 4n : head(wbPair));
  const compKey = al_at(compiler, 1n);
  const compilerLabel = al_at(compiler, 2n);
  const keyPath = al_vec_get_or(compiler, 5n, null);
  const stagingDir = al_vec_get_or(compiler, 6n, null);
  const stageInfo = al_vec_get_or(compiler, 8n, null);
  const preUpaths = al_vec_get_or(compiler, 9n, null);
  const tcMode = al_vec_get_or(compiler, 10n, "");
  const acrM = xalAcrModeOf(tcMode);
  const isWin = al_equal(target, "x86_64-pc-windows-msvc");
  const tScan0 = sysTimeNs();
  if ((!(al_equal(acrM, "")))) {
    return xalFailStaged(stageInfo, ("--acr / --acr-coop is not supported on --target " + target + " in alien-link"));
  } else {
    const [userPaths, merr] = (al_truthy(preUpaths) ? [preUpaths, null] : xalReadManifest(manifestPath));
    if (al_truthy(merr)) {
      return xalFailStaged(stageInfo, merr);
    } else {
      const planP = (outPath + (al_truthy(isWin) ? ".win64-link.json" : ".ios-link.json"));
      const planErr = xalMachoPlanSafeErr(planP, cacheDir, keyPath, stagingDir, compilerLabel, manifestPath, userPaths);
      if (al_truthy(planErr)) {
        return xalFailStaged(stageInfo, planErr);
      } else {
        const [fstats, srcMap, ferr] = xalHashAllSourcesWithSrcs(userPaths, nw);
        if (al_truthy(ferr)) {
          return xalFailStaged(stageInfo, ferr);
        } else {
          const fvec = vec(...fstats);
          const nUser = al_len(fvec);
          const [metas, modOwner, parseHits, parseMisses] = xalMachoLoadMetasLoop(0n, nUser, fvec, srcMap, compKey, cacheDir, null, new Map(), 0n, 0n);
          const scanNs = al_wrap((sysTimeNs() - tScan0));
          const tComp0 = sysTimeNs();
          const topoIdxs = xalMachoTopoAll(0n, nUser, metas, modOwner, new Map(), null);
          const ordHashes = xalMachoIdxField(topoIdxs, fvec, 4n, null);
          const [objPath, objBytes, objHit, oerr] = xalExtEnsureObj(target, topoIdxs, fvec, ordHashes, srcMap, compiler, tcMode, cacheDir);
          if (al_truthy(oerr)) {
            return xalFailStaged(stageInfo, oerr);
          } else {
            const compNs = al_wrap((sysTimeNs() - tComp0));
            const tLnk0 = sysTimeNs();
            const arBytes = (al_truthy(isWin) ? xalCoffLibPack("app.obj", objBytes) : xalBsdArPack("app.o", objBytes));
            const planJson = xalExtLinkPlanJson(target, outPath, objPath, parseHits, parseMisses, objHit);
            const linkErr = xalMachoPublishPair(outPath, arBytes, planP, planJson, stageInfo);
            if (al_truthy(linkErr)) {
              return xalFailStaged(stageInfo, linkErr);
            } else {
              const lnkNs = al_wrap((sysTimeNs() - tLnk0));
              const totNs = al_wrap((sysTimeNs() - tTot0));
              const outBs = al_or(xalReadInput(outPath), () => "");
              const outSz = al_len(outBs);
              xalCleanupStageInfo(stageInfo);
              return [[
                outPath,
                manifestPath,
                compilerLabel,
                cacheDir,
                nUser,
                nUser,
                null,
                parseHits,
                parseMisses,
                parseHits,
                parseMisses,
                objHit,
                null,
                al_wrap(al_div(al_wrap((scanNs + 50000n)), 100000n)),
                al_wrap(al_div(al_wrap((compNs + 50000n)), 100000n)),
                0n,
                al_wrap(al_div(al_wrap((lnkNs + 50000n)), 100000n)),
                al_wrap(al_div(al_wrap((totNs + 50000n)), 100000n)),
                outSz,
                al_len(objBytes),
                0n,
                0n,
                0n,
                0n,
                0n,
                target,
                planP
              ], null];
            }
          }
        }
      }
    }
  }
}

/** True when `tc-mode` carries the `-g` / `--debug-info` (`+dbg`) flag. */
/** @param {string} tcMode @returns {boolean} */
function xalDbgModeP(tcMode) {
  return al_bool((stringFind(tcMode, "+dbg", 0n) >= 0n));
}

/** Convert one lowercase/uppercase hex ASCII byte to 0..15, or -1 if invalid. */
// local
/** @param {bigint} c @returns {bigint} */
function xalDbgHexVal(c) {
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

/** Decode a hex-encoded byte string `s` from `i` to `n`. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {XalStrlist} acc @returns {string} */
function xalDbgHexDecode(s, i, n, acc) {
  if ((al_wrap((i + 1n)) >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const hi = xalDbgHexVal(al_at(s, i));
    const lo = xalDbgHexVal(al_at(s, al_wrap((i + 1n))));
    if (((hi < 0n) || (lo < 0n))) {
      return bytesConcat(reverse(acc));
    } else {
      return xalDbgHexDecode(s, al_wrap((i + 2n)), n, cons(bytesByte((al_wrap((hi << 4n)) | lo)), acc));
    }
  }
}

/** Extract all `+dmap:<hex>` `--debug-prefix-map` `(old . new)` pairs from `tc-mode` in CLI order. */
// local
/** @param {string} tcMode @param {bigint} pos @param {readonly XalStrpair[]} acc @returns {readonly XalStrpair[]} */
function xalDbgExtractMaps(tcMode, pos, acc) {
  const hit = stringFind(tcMode, "+dmap:", pos);
  if ((hit < 0n)) {
    return reverse(acc);
  } else {
    const hs = al_wrap((hit + 6n));
    const nxt = stringFind(tcMode, "+", hs);
    const he = ((nxt < 0n) ? al_len(tcMode) : nxt);
    const raw = xalDbgHexDecode(al_sub(tcMode, hs, he), 0n, al_wrap((he - hs)), null);
    const eqp = stringFind(raw, "=", 0n);
    const acc2 = (
      (eqp > 0n)
        ? cons(cons(al_sub(raw, 0n, eqp), al_sub(raw, al_wrap((eqp + 1n)), al_len(raw))), acc)
        : acc
    );
    return xalDbgExtractMaps(tcMode, he, acc2);
  }
}

/** Format `s` as an Alien double-quoted string literal escaping `\`, `"`, `\n`, `\r`, `\t` and dropping raw controls. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {XalStrlist} acc @returns {string} */
function xalDbgLispStrLoop(s, i, n, acc) {
  if ((i >= n)) {
    return ("\"" + bytesConcat(reverse(acc)) + "\"");
  } else {
    const c = al_at(s, i);
    return xalDbgLispStrLoop(s, al_wrap((i + 1n)), n, ((c === 92n) ? cons("\\\\", acc) : ((c === 34n) ? cons("\\\"", acc) : ((c === 10n) ? cons("\\n", acc) : ((c === 13n) ? cons("\\r", acc) : ((c === 9n) ? cons("\\t", acc) : (((c < 32n) || (c === 127n)) ? acc : cons(bytesByte(c), acc))))))));
  }
}

/** Format a list of strings as an Alien string list literal `("a" "b" ...)`. */
// local
/** @param {XalStrlist} xs @param {XalStrlist} acc @returns {string} */
function xalDbgLispSlist(xs, acc) {
  if ((xs === null)) {
    return ("(" + bytesConcat(reverse(acc)) + ")");
  } else {
    return xalDbgLispSlist(tail(xs), cons((((acc === null) ? "" : " ") + xalDbgLispStrLoop(head(xs), 0n, al_len(head(xs)), null)), acc));
  }
}

/** Format a list of `(old . new)` pairs as an Alien alist literal `(("old" . "new") ...)`. */
// local
/** @param {readonly XalStrpair[]} ps @param {XalStrlist} acc @returns {string} */
function xalDbgLispPlist(ps, acc) {
  if ((ps === null)) {
    return ("(" + bytesConcat(reverse(acc)) + ")");
  } else {
    const p = head(ps);
    return xalDbgLispPlist(tail(ps), cons(
      (((acc === null) ? "" : " ") + "(" + xalDbgLispStrLoop(head(p), 0n, al_len(head(p)), null) + " . " + xalDbgLispStrLoop(tail(p), 0n, al_len(tail(p)), null) + ")"),
      acc
    ));
  }
}

/** Resolve the current working directory via `pwd`, falling back to `"/"`. */
// local
/** @caps (!exec !try) @returns {string} */
function xalDbgCwd() {
  const r = sysExec(["pwd"], "");
  const o = head(tail(r));
  if (((head(r) === 0n) && (al_len(o) > 1n))) {
    return al_sub(o, 0n, al_wrap((al_len(o) - 1n)));
  } else {
    return "/";
  }
}

/** Make relative paths absolute against `cwd` while preserving manifest order. */
// local
/** @param {string} cwd @param {XalStrlist} ps @param {XalStrlist} acc @returns {XalStrlist} */
function xalDbgAbsPaths(cwd, ps, acc) {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    const ap = (((al_len(p) > 0n) && (al_at(p, 0n) === 47n)) ? p : xalPathJoin(cwd, p));
    return xalDbgAbsPaths(cwd, tail(ps), cons(ap, acc));
  }
}

/** Collect source hashes from `fvec` in manifest order `0..n-1`. */
// local
/** @param {readonly unknown[]} fvec @param {bigint} i @param {bigint} n @param {XalStrlist} acc @returns {XalStrlist} */
function xalDbgOrderedHashes(fvec, i, n, acc) {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xalDbgOrderedHashes(fvec, al_wrap((i + 1n)), n, cons(al_at(al_at(fvec, i), 4n), acc));
  }
}

/** True when `bs` begins with a valid 64-byte ELF header (`\x7fELF`). */
// local
/** @param {unknown} bs @returns {boolean} */
function xalDbgElfValidP(bs) {
  return (
    stringp(bs) &&
    (
      al_bool((al_len(bs) >= 64n)) &&
      (
        al_bool((al_at(bs, 0n) === 127n)) &&
        (
          al_bool((al_at(bs, 1n) === 69n)) &&
          (al_bool((al_at(bs, 2n) === 76n)) && al_bool((al_at(bs, 3n) === 70n)))
        )
      )
    )
  );
}

/** Build compiler argv for Linux ELF64 `-g` build using the verified compiler snapshot, placing compiler-side flags after `--`. */
// local
/** @param {string} compBin @param {string} target @param {string} tcMode @param {string} manPath @param {string} outElf @param {string} dbgSpec @returns {XalStrlist} */
function xalDbgCompileArgv(compBin, target, tcMode, manPath, outElf, dbgSpec) {
  const isA64 = al_equal(target, "aarch64-linux");
  const o2 = xalO2ModeP(tcMode);
  const acr = xalAcrModeOf(tcMode);
  const vir = xalVerifyIrModeP(tcMode);
  const plus = stringFind(tcMode, "+", 0n);
  const tcm = ((plus < 0n) ? tcMode : al_sub(tcMode, 0n, plus));
  const entry = ((!(al_equal(acr, ""))) ? (al_truthy(isA64) ? "xa-acr-compile-a64-elf-opts" : "xa-acr-compile-elf-opts") : (al_truthy(vir) ? "xa-compile-air-elf-verified" : (al_truthy(isA64) ? "xa-compile-air-a64-elf-dbg" : "xa-compile-air-m4b-elf-dbg")));
  const argsS = ((!(al_equal(acr, ""))) ? ("(" + (al_truthy(o2) ? "t " : "nil ") + (al_equal(acr, "acr-coop") ? "nil " : "t ") + "nil \"all\" nil " + dbgSpec + ")") : (al_truthy(vir) ? ("(\"all\" t nil t " + (al_truthy(o2) ? "t " : "nil ") + "nil nil " + (al_truthy(isA64) ? "t " : "nil ") + dbgSpec + ")") : ("(\"all\" t nil t " + (al_truthy(o2) ? "t " : "nil ") + "nil nil " + dbgSpec + ")")));
  const b0 = [compBin, "--call", entry, "--aln-manifest", manPath, "--args", argsS, "--out-elf", outElf];
  const b1 = (al_equal(tcm, "strict") ? append(b0, ["--strict-types"]) : (al_equal(tcm, "notc") ? append(b0, ["--no-typecheck"]) : b0));
  const lse = (al_truthy(isA64) ? xalA64LseDdFlag(tcMode) : null);
  const dp = (al_truthy(isA64) ? xalA64DpDdFlag(tcMode) : null);
  const fpc = al_bool((stringFind(tcMode, "+fp-contract=fast", 0n) >= 0n));
  const extra = append(
    (al_truthy(vir) ? ["--verify-ir"] : null),
    append(
      (al_truthy(fpc) ? ["--fp-contract=fast"] : null),
      append((al_truthy(lse) ? [lse] : null), (al_truthy(dp) ? [dp] : null))
    )
  );
  if (al_truthy(extra)) {
    return append(b1, cons("--", extra));
  } else {
    return b1;
  }
}

/** Re-verify every manifest source file still matches its pre-compile digest before publishing to the cache. */
// local
/** @param {XalStrlist} ps @param {XalStrlist} hs @caps (!fs-ro !try) @returns {boolean} */
function xalDbgHashesMatchP(ps, hs) {
  if ((ps === null)) {
    return al_bool((hs === null));
  } else if ((hs === null)) {
    return null;
  } else if ((xalReadMatchingSource(head(ps), head(hs)) === null)) {
    return null;
  } else {
    return xalDbgHashesMatchP(tail(ps), tail(hs));
  }
}

/** Read a little-endian unsigned 64-bit integer from `bs` at byte offset `off`. */
// local
/** @param {string} bs @param {bigint} off @returns {bigint} */
function xalDbgRdU64Le(bs, off) {
  return (al_at(bs, off) | (al_wrap((al_at(bs, al_wrap((off + 1n))) << 8n)) | (al_wrap((al_at(bs, al_wrap((off + 2n))) << 16n)) | (al_wrap((al_at(bs, al_wrap((off + 3n))) << 24n)) | (al_wrap((al_at(bs, al_wrap((off + 4n))) << 32n)) | (al_wrap((al_at(bs, al_wrap((off + 5n))) << 40n)) | (al_wrap((al_at(bs, al_wrap((off + 6n))) << 48n)) | al_wrap((al_at(bs, al_wrap((off + 7n))) << 56n)))))))));
}

/** Encode a 64-bit integer as 8 little-endian bytes. */
// local
/** @param {bigint} v @returns {string} */
function xalDbgWrU64Le(v) {
  return bytesConcat(
    [
      bytesByte((v & 255n)),
      bytesByte(((v >> 8n) & 255n)),
      bytesByte(((v >> 16n) & 255n)),
      bytesByte(((v >> 24n) & 255n)),
      bytesByte(((v >> 32n) & 255n)),
      bytesByte(((v >> 40n) & 255n)),
      bytesByte(((v >> 48n) & 255n)),
      bytesByte(((v >> 56n) & 255n))
    ]
  );
}

/** Expand the RW `PT_LOAD` segment's `p_memsz` by `bss-size - 180224` when `--bss-size > 180224`. */
// local
/** @param {string} bs @param {bigint} bssSize @returns {(string | null)} */
function xalDbgPatchBssSize(bs, bssSize) {
  if ((bssSize === 180224n)) {
    return bs;
  } else if (((al_len(bs) < 176n) ||
    (!(al_at(bs, 120n) === 1n)) ||
    (!(al_at(bs, 121n) === 0n)) ||
    (!(al_at(bs, 122n) === 0n)) ||
    (!(al_at(bs, 123n) === 0n)) ||
    (!(al_at(bs, 124n) === 6n)) ||
    (!(al_at(bs, 125n) === 0n)) ||
    (!(al_at(bs, 126n) === 0n)) ||
    (!(al_at(bs, 127n) === 0n)))) {
    return null;
  } else {
    const oldMemsz = xalDbgRdU64Le(bs, 160n);
    const newMemsz = al_wrap((oldMemsz + al_wrap((bssSize - 180224n))));
    return bytesConcat([al_sub(bs, 0n, 160n), xalDbgWrU64Le(newMemsz), al_sub(bs, 168n, al_len(bs))]);
  }
}

/** Compile or reuse a content-addressed whole-program Linux ELF64 `-g` executable in `cache-dir` with key-bound SHA-256 verification. */
// local
/** @param {string} target @param {XalStrlist} absPaths @param {XalStrlist} ordHashes @param {readonly unknown[]} compiler @param {string} tcMode @param {bigint} bssSize @param {string} cacheDir @param {string} cwd @caps (!io !fs !exec !try) */
function xalDbgEnsureElf(target, absPaths, ordHashes, compiler, tcMode, bssSize, cacheDir, cwd) {
  const compKey = al_at(compiler, 1n);
  const dkey = xalHash16Multi(
    cons(
      "elf-dbg-v1",
      cons(
        compKey,
        cons(target, cons(tcMode, cons(al_str(bssSize), cons(cwd, append(absPaths, ordHashes)))))
      )
    )
  );
  const elfPath = xalPathJoin(cacheDir, ("elfdbg_" + dkey + ".elf"));
  const shaPath = xalPathJoin(cacheDir, ("elfdbg_" + dkey + ".sha256"));
  const cElf = xalReadInput(elfPath);
  const cSha = xalReadInput(shaPath);
  const hitP = (
    al_truthy(xalDbgElfValidP(cElf))
      ? (stringp(cSha) && al_equal(xalSha256Hex(("ELF-DBG-V1\n" + dkey + "\n" + cElf)), cSha))
      : null
  );
  if (al_truthy(hitP)) {
    return [cElf, true, null];
  } else {
    const snap0 = al_at(compiler, 0n);
    const compBytes = al_vec_get_or(compiler, 7n, null);
    const compBin = ((stringp(snap0) && (al_len(snap0) > 0n)) ? snap0 : (stringp(compBytes) ? xalEnsureCachedCompilerSnap(cacheDir, compKey, compBytes) : null));
    if ((compBin === null)) {
      return [null, null, "Cannot materialize private compiler snapshot for -g ELF64 build"];
    } else {
      const tag = al_str(sysTimeNs());
      const tmpMan = (elfPath + ".man." + tag);
      const tmpElf = (elfPath + ".tmp." + tag);
      const tmpSha = (shaPath + ".tmp." + tag);
      const pmaps = xalDbgExtractMaps(tcMode, 0n, null);
      const dspec = ("(" + xalDbgLispStrLoop(cwd, 0n, al_len(cwd), null) + " " + xalDbgLispSlist(reverse(absPaths), null) + " () " + xalDbgLispPlist(pmaps, null) + " nil)");
      const wmOk = bytesWriteFile(bytesConcat(xalMachoManLines(absPaths, null)), tmpMan, 384n);
      if ((!al_truthy(wmOk))) {
        xaTry(
          (() => {
            return sysUnlink(tmpMan);
          })
        );
        return [null, null, "Cannot write temporary manifest for -g ELF64 build"];
      } else {
        const ex = sysExec(xalDbgCompileArgv(compBin, target, tcMode, tmpMan, tmpElf, dspec), "");
        xaTry(
          (() => {
            return sysUnlink(tmpMan);
          })
        );
        if ((!(head(ex) === 0n))) {
          xaTry(
            (() => {
              return sysUnlink(tmpElf);
            })
          );
          return [null, null, ("-g ELF64 compile failed: " + nth(2n, ex) + head(tail(ex)))];
        } else if ((!(al_truthy(xalDbgHashesMatchP(absPaths, ordHashes))))) {
          xaTry(
            (() => {
              return sysUnlink(tmpElf);
            })
          );
          return [null, null, "Source changed during -g ELF64 build"];
        } else {
          const bs0 = xalReadInput(tmpElf);
          if ((!al_truthy(xalDbgElfValidP(bs0)))) {
            xaTry(
              (() => {
                return sysUnlink(tmpElf);
              })
            );
            return [null, null, "Invalid ELF64 binary emitted for -g build"];
          } else {
            const bs = xalDbgPatchBssSize(bs0, bssSize);
            if ((bs === null)) {
              xaTry(
                (() => {
                  return sysUnlink(tmpElf);
                })
              );
              return [null, null, "Cannot patch RW PT_LOAD p_memsz for --bss-size in -g ELF64"];
            } else {
              const wroteP = ((bssSize === 180224n) ? true : bytesWriteFile(bs, tmpElf, 384n));
              const dig = xalSha256Hex(("ELF-DBG-V1\n" + dkey + "\n" + bs));
              const chOk = (al_truthy(wroteP) ? al_bool((head(sysExec(["/bin/chmod", "0600", tmpElf], "")) === 0n)) : null);
              const pubOk = (
                al_truthy(chOk)
                  ? (
                    al_truthy(bytesWriteFile(dig, tmpSha, 384n))
                      ? (al_truthy(sysRename(tmpElf, elfPath)) ? sysRename(tmpSha, shaPath) : null)
                      : null
                  )
                  : null
              );
              if (al_truthy(pubOk)) {
                return [bs, null, null];
              } else {
                xaTry(
                  (() => {
                    return sysUnlink(tmpElf);
                  })
                );
                xaTry(
                  (() => {
                    return sysUnlink(tmpSha);
                  })
                );
                return [null, null, ("Cannot publish cached -g ELF64 binary: " + elfPath)];
              }
            }
          }
        }
      }
    }
  }
}

/** Whole-program cached Linux ELF64 `-g` builder preserving full DWARF sections across all manifest modules. */
/** @param {string} target @param {string} manifestPath @param {string} outElf @param {readonly unknown[]} compiler @param {string} cacheDir @param {XalIntpair} wbPair @param {bigint} tTot0 @caps (!io !fs !exec !actors !try) */
function xalBuildLinuxDbgManifest(target, manifestPath, outElf, compiler, cacheDir, wbPair, tTot0) {
  const nw = ((head(wbPair) <= 0n) ? 4n : head(wbPair));
  const bssSize = tail(wbPair);
  const compilerLabel = al_at(compiler, 2n);
  const keyPath = al_vec_get_or(compiler, 5n, null);
  const stagingDir = al_vec_get_or(compiler, 6n, null);
  const stageInfo = al_vec_get_or(compiler, 8n, null);
  const preUpaths = al_vec_get_or(compiler, 9n, null);
  const tcMode = al_vec_get_or(compiler, 10n, "");
  const tScan0 = sysTimeNs();
  const planPath = xalPathJoin(cacheDir, xalPlanFileNameFor(target));
  if ((bssSize < 180224n)) {
    return xalFailStaged(stageInfo, "--bss-size < 180224 is not supported with -g (minimum runtime BSS is 180224)");
  } else {
    return xalLetChain(
      xalFailStaged(stageInfo),
      (bindOk(calias(cerr), xalOutputCacheAlias(outElf, cacheDir, keyPath, planPath, stagingDir)))(
        failIf(calias),
        (() => {
          const [userPaths, merr] = (al_truthy(preUpaths) ? [preUpaths, null] : xalReadManifest(manifestPath));
          return null;
        })(),
        (() => {
          const [alias, aliasErr] = (
          ((!al_truthy(merr)) && (preUpaths === null))
            ? xalOutputInputAlias(outElf, cons(compilerLabel, cons(manifestPath, userPaths)))
            : [null, null]
        );
          return null;
        })(),
        failIf(merr),
        failIf(aliasErr),
        failWhen(alias, ("XAO output aliases a build input: " + alias)),
        bindOk(fstats(srcMap, ferr), xalHashAllSourcesWithSrcs(userPaths, nw))
      ),
      (() => {
        const dupErr = xalManifestDupErrWithSrcs(userPaths, nw, srcMap);
        if (stringp(dupErr)) {
          return xalFailStaged(stageInfo, dupErr);
        } else {
          const fvec = vec(...fstats);
          const nUser = al_len(fvec);
          const cwd = xalDbgCwd();
          const absPaths = xalDbgAbsPaths(cwd, userPaths, null);
          const ordHashes = xalDbgOrderedHashes(fvec, 0n, nUser, null);
          const scanNs = al_wrap((sysTimeNs() - tScan0));
          const tComp0 = sysTimeNs();
          const [elfBytes, hitP, cerr2] = xalDbgEnsureElf(target, absPaths, ordHashes, compiler, tcMode, bssSize, cacheDir, cwd);
          if (al_truthy(cerr2)) {
            return xalFailStaged(stageInfo, cerr2);
          } else {
            const compNs = al_wrap((sysTimeNs() - tComp0));
            const tLnk0 = sysTimeNs();
            if ((!(al_truthy(xalPublishElfWithStage(elfBytes, outElf, stageInfo))))) {
              return xalFailStaged(stageInfo, ("Failed to publish -g ELF64 atomically to " + outElf));
            } else {
              const lnkNs = al_wrap((sysTimeNs() - tLnk0));
              const totNs = al_wrap((sysTimeNs() - tTot0));
              const hits = (al_truthy(hitP) ? 1n : 0n);
              const misses = (al_truthy(hitP) ? 0n : 1n);
              xalCleanupStageInfo(stageInfo);
              return [[
                outElf,
                manifestPath,
                compilerLabel,
                cacheDir,
                nUser,
                nUser,
                true,
                hits,
                misses,
                hits,
                misses,
                hitP,
                true,
                al_wrap(al_div(al_wrap((scanNs + 50000n)), 100000n)),
                al_wrap(al_div(al_wrap((compNs + 50000n)), 100000n)),
                0n,
                al_wrap(al_div(al_wrap((lnkNs + 50000n)), 100000n)),
                al_wrap(al_div(al_wrap((totNs + 50000n)), 100000n)),
                al_len(elfBytes),
                0n,
                0n,
                0n,
                0n,
                0n,
                0n,
                "linux-dbg-elf",
                target
              ], null];
            }
          }
        }
      })()
    );
  }
}

