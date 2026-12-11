// [Alien pure view (js) | 57 fns, 0 structs | 0 effectful]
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** True when `f` is a raw `(newtype ...)` or `(macros/newtype ...)` declaration (or `<alias>/newtype`). */
// local
/** @returns {boolean} */
function xalT21aRawHeadP(f, aliases) {
  return (
    pairp(f)
      ? (
        al_truthy(xalProperListP(f))
          ? (
            symbolp(head(f))
              ? (
                (!(head(f) === null))
                  ? (() => {
                    const h = stringDowncase(al_str(head(f)));
                    return (
                      al_equal(h, "newtype") ||
                      (al_equal(h, "macros/newtype") || (al_bool((!(aliases === null))) && al_bool(aliases.has(h))))
                    );
                  })()
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** True when `ty` is an internal `(__xa_ntbase <base>)` newtype carrier marker. */
/** @returns {boolean} */
function xalT21aNtbaseP(ty) {
  return (
    pairp(ty)
      ? (
        al_truthy(xalProperListP(ty))
          ? (
            al_bool((xalProperListLen(ty) === 2n)) &&
            (
              symbolp(head(ty)) &&
              (al_bool((!(head(ty) === null))) && al_equal(stringDowncase(al_str(head(ty))), "__xa_ntbase"))
            )
          )
          : null
      )
      : null
  );
}

/**
 * Extracts `(cons field base)` from a carrier field spec `(field (__xa_ntbase base))`,
 * `(field (__xa_ntbase base) pred ...)` (post-refinement-desugar shape), or parenthesized `((...))`.
 */
// local
function xalT21aCarrierField(f) {
  if ((pairp(f) &&
    al_truthy(xalProperListP(f)) &&
    (xalProperListLen(f) === 3n) &&
    symbolp(head(f)) &&
    (al_eq(head(f), sym("struct")) || al_eq(head(f), sym("defstruct"))))) {
    const f2 = nth(2n, f);
    const fld = (
      (pairp(f2) && al_truthy(xalProperListP(f2)) && (xalProperListLen(f2) === 1n) && pairp(head(f2)))
        ? head(f2)
        : f2
    );
    const fln = ((pairp(fld) && al_truthy(xalProperListP(fld))) ? xalProperListLen(fld) : 0n);
    if (((fln >= 2n) &&
      symbolp(head(fld)) &&
      (!(head(fld) === null)) &&
      al_truthy(xalT21aNtbaseP(head(tail(fld)))))) {
      const inner = head(tail(head(tail(fld))));
      if ((fln === 2n)) {
        return cons(head(fld), inner);
      } else {
        return cons(
          head(fld),
          cons(inner, cons(sym("nt-b"), xalT12SubstList(tail(tail(fld)), head(fld), sym("nt-b"), null)))
        );
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Unwraps `(__xa_ntbase base)` (and any refinement wrapper) for trait-pass struct field scans. */
function xalT21aStripNtbase(ty) {
  const t1 = (al_truthy(xalT21aNtbaseP(ty)) ? head(tail(ty)) : ty);
  if (al_truthy(xalT12RefineFormP(t1, null))) {
    return head(t1);
  } else {
    return t1;
  }
}

/** Unwraps `(__xa_ntbase ...)` inside a single flattened `(field type)` struct spec for trait-pass scans. */
function xalT21aFlatField(fld) {
  if ((pairp(fld) &&
    al_truthy(xalProperListP(fld)) &&
    (xalProperListLen(fld) >= 2n) &&
    al_truthy(xalT21aNtbaseP(head(tail(fld)))))) {
    return [head(fld), xalT21aStripNtbase(head(tail(fld)))];
  } else {
    return fld;
  }
}

/** True when `f` is a compiler `--macroexpand` newtype carrier `(struct hdr (field (__xa_ntbase base)))`. */
// local
/** @returns {boolean} */
function xalT21aCarrierP(f) {
  return al_bool((!(xalT21aCarrierField(f) === null)));
}

/** Collects `"<alias>/newtype"` keys from `(import macros :as <alias>)` forms in the current scope. */
// local
function xalT21aMacroAliases(forms, acc) {
  if ((!pairp(forms))) {
    return acc;
  } else {
    const f = head(forms);
    return xalT21aMacroAliases(tail(forms), (
      (pairp(f) &&
        al_truthy(xalProperListP(f)) &&
        (xalProperListLen(f) >= 4n) &&
        symbolp(head(f)) &&
        al_equal(stringDowncase(al_str(head(f))), "import") &&
        symbolp(nth(1n, f)) &&
        al_equal(stringDowncase(al_str(nth(1n, f))), "macros") &&
        symbolp(nth(2n, f)) &&
        al_equal(stringDowncase(al_str(nth(2n, f))), ":as") &&
        symbolp(nth(3n, f)) &&
        (!(nth(3n, f) === null)))
        ? mapPut(acc, (stringDowncase(al_str(nth(3n, f))) + "/newtype"), true)
        : acc
    ));
  }
}

/** Fast-path scan: true when `forms` (top-level or directly inside any `(module ...)`) contains a newtype or carrier. */
/** @returns {boolean} */
function xalT21aPresentP(forms, aliases) {
  if ((!pairp(forms))) {
    return null;
  } else if ((al_truthy(xalT21aRawHeadP(head(forms), aliases)) || al_truthy(xalT21aCarrierP(head(forms))))) {
    return true;
  } else if ((pairp(head(forms)) &&
    al_truthy(xalProperListP(head(forms))) &&
    al_eq(head(head(forms)), sym("module")) &&
    pairp(tail(head(forms))) &&
    al_truthy((() => {
      const mb = tail(tail(head(forms)));
      return xalT21aPresentP(mb, xalT21aMacroAliases(mb, aliases));
    })()))) {
    return true;
  } else {
    return xalT21aPresentP(tail(forms), aliases);
  }
}

/** Reserved type names that a newtype declaration cannot shadow. */
// local
/** @param {string} s @returns {boolean} */
function xalT21aReservedTypeP(s) {
  return al_or(
    xalReservedTypeNameP(stringToSymbol(s)),
    () => (
      al_equal(s, "or") ||
      (
        al_equal(s, "?") ||
        (
          al_equal(s, "tuple") ||
          (
            al_equal(s, "fn") ||
            (
              al_equal(s, "function") ||
              (
                al_equal(s, "record") ||
                (
                  al_equal(s, "!record") ||
                  (
                    al_equal(s, "values") ||
                    (
                      al_equal(s, "dyn") ||
                      (al_equal(s, "t") || (al_equal(s, "nil") || (al_equal(s, "_") || al_equal(s, "newtype"))))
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

/** True for a valid newtype name symbol. */
// local
/** @returns {boolean} */
function xalT21aValidTypeNameP(s) {
  return (
    symbolp(s)
      ? (
        (!(s === null))
          ? (
            (!(al_eq(s, true)))
              ? (() => {
                const low = stringDowncase(al_str(s));
                return (
                  al_bool((al_len(low) > 0n)) &&
                  (
                    al_bool((!(al_at(low, 0n) === 58n))) &&
                    (
                      al_bool((!(al_at(low, 0n) === 33n))) &&
                      (al_bool((!(al_at(low, 0n) === 38n))) && al_bool((!al_truthy(xalT21aReservedTypeP(low)))))
                    )
                  )
                );
              })()
              : null
          )
          : null
      )
      : null
  );
}

/** True for a packed vector base name. */
// local
/** @param {string} s @returns {boolean} */
function xalT21aPackedVecP(s) {
  return (
    al_equal(s, "i64-vec") ||
    (
      al_equal(s, "f64-vec") ||
      (al_equal(s, "f32-vec") || (al_equal(s, "i32-vec") || al_equal(s, "u8-vec")))
    )
  );
}

/** True for a `!`-prefixed FBIP container base name. */
// local
/** @param {string} rest @returns {boolean} */
function xalT21aBangBaseP(rest) {
  return (
    al_equal(rest, "vec")
      ? true
      : (
        al_equal(rest, "map")
          ? true
          : (al_equal(rest, "strbuf") ? true : (al_equal(rest, "record") ? true : xalT21aPackedVecP(rest)))
      )
  );
}

/** True for a valid newtype parameter: plain type variable `a` or effect variable `!e`. */
// local
/** @returns {boolean} */
function xalT21aValidTparamP(p) {
  return (
    symbolp(p)
      ? (
        (!(p === null))
          ? (
            (!(al_eq(p, true)))
              ? (() => {
                const low = stringDowncase(al_str(p));
                if ((al_len(low) === 0n)) {
                  return null;
                } else if ((al_at(low, 0n) === 33n)) {
                  const rest = al_sub(low, 1n, al_len(low));
                  return (
                    al_bool((al_len(rest) > 0n)) &&
                    (
                      al_bool((!(al_equal(rest, "pure")))) &&
                      (
                        al_bool((!(al_equal(rest, "unique")))) &&
                        (
                          al_bool((!al_truthy(xalT21aBangBaseP(rest)))) &&
                          al_bool((!(al_truthy(member(rest, ["io", "fs", "fs-ro", "fs-rw", "net", "exec", "actors", "jit", "try", "dyn", "ffi"])))))
                        )
                      )
                    )
                  );
                } else {
                  return (
                    al_bool((!(al_at(low, 0n) === 58n))) &&
                    (al_bool((!(al_at(low, 0n) === 38n))) && al_bool((!al_truthy(xalT21aReservedTypeP(low)))))
                  );
                }
              })()
              : null
          )
          : null
      )
      : null
  );
}

/** Validates a non-empty list of newtype parameters with no duplicates. */
// local
/** @returns {XalRespair} */
function xalT21aChkTparams(tps, seen) {
  if ((tps === null)) {
    return cons(true, true);
  } else if ((!pairp(tps))) {
    return cons(null, "newtype: invalid type header");
  } else if ((!al_truthy(xalT21aValidTparamP(head(tps))))) {
    return cons(null, ("newtype: invalid type parameter " + al_str(head(tps))));
  } else if (seen.has(stringDowncase(al_str(head(tps))))) {
    return cons(null, ("newtype: duplicate type parameter " + al_str(head(tps))));
  } else {
    return xalT21aChkTparams(tail(tps), mapPut(seen, stringDowncase(al_str(head(tps))), true));
  }
}

/** Validates a newtype header `Name` or `(Name tparam ...)`, returning `(cons t (cons name tparams))`. */
// local
/** @returns {XalRespair} */
function xalT21aChkHdr(hdr) {
  if (symbolp(hdr)) {
    if (al_truthy(xalT21aValidTypeNameP(hdr))) {
      return cons(true, cons(hdr, null));
    } else {
      return cons(null, ("newtype: invalid type name " + al_str(hdr)));
    }
  } else if ((pairp(hdr) && al_truthy(xalProperListP(hdr)))) {
    if ((!al_truthy(xalT21aValidTypeNameP(head(hdr))))) {
      return cons(null, ("newtype: invalid type name " + al_str(head(hdr))));
    } else if ((tail(hdr) === null)) {
      return cons(null, ("newtype: generic type header expects at least 1 type parameter " + al_str(hdr)));
    } else {
      return xalLetOk((_ok(xalT21aChkTparams(tail(hdr), new Map())))(), cons(true, cons(head(hdr), tail(hdr))));
    }
  } else {
    return cons(null, ("newtype: invalid type header " + al_str(hdr)));
  }
}

/** Validates the surface base type expression of a newtype declaration. */
// local
/** @returns {XalRespair} */
function xalT21aChkBase(base) {
  if ((symbolp(base) && (!(base === null)) && (!(al_eq(base, true))))) {
    const low = stringDowncase(al_str(base));
    if (((al_at(low, 0n) === 33n) &&
      (!((al_len(low) > 1n) && al_truthy(xalT21aBangBaseP(al_sub(low, 1n, al_len(low)))))))) {
      return cons(null, ("newtype: invalid base type " + al_str(base)));
    } else {
      return cons(true, base);
    }
  } else if ((pairp(base) && al_truthy(xalProperListP(base)) && (!(head(base) === null)))) {
    return cons(true, base);
  } else {
    return cons(null, ("newtype: invalid base type " + al_str(base)));
  }
}

/** Validates the field name of a newtype declaration (rejecting `p`, `_`, keywords, booleans). */
// local
/** @returns {XalRespair} */
function xalT21aChkField(fld) {
  if ((symbolp(fld) &&
    (!(fld === null)) &&
    (!(al_eq(fld, true))) &&
    al_truthy((() => {
      const low = stringDowncase(al_str(fld));
      return (
        al_bool((al_len(low) > 0n)) &&
        (
          al_bool((!(al_equal(low, "p")))) &&
          (
            al_bool((!(al_equal(low, "_")))) &&
            (
              al_bool((!(al_at(low, 0n) === 58n))) &&
              (al_bool((!(al_at(low, 0n) === 33n))) && al_bool((!(al_at(low, 0n) === 38n))))
            )
          )
        )
      );
    })()))) {
    return cons(true, fld);
  } else {
    return cons(null, ("newtype: invalid field name " + al_str(fld)));
  }
}

/** Rejects any newtype header type parameter used as a vector length index in `base` (message 17). */
// local
/** @returns {XalRespair} */
function xalT21aChkNoLenParam(stk, tpSet) {
  if ((stk === null)) {
    return cons(true, true);
  } else if (pairp(head(stk))) {
    const e = head(stk);
    if ((al_truthy(xalProperListP(e)) && symbolp(head(e)) && (!(head(e) === null)))) {
      const h = xalUnbangTypeStr(head(e));
      const ln = xalProperListLen(e);
      if (((al_equal(h, "vec") || al_equal(h, "vector")) &&
        (ln === 3n) &&
        symbolp(nth(2n, e)) &&
        tpSet.has(stringDowncase(al_str(nth(2n, e)))))) {
        return cons(
          null,
          ("newtype: length parameter " + al_str(nth(2n, e)) + " is not supported in a newtype header")
        );
      } else if ((al_truthy(xalT21aPackedVecP(h)) &&
        (ln === 2n) &&
        symbolp(nth(1n, e)) &&
        tpSet.has(stringDowncase(al_str(nth(1n, e)))))) {
        return cons(
          null,
          ("newtype: length parameter " + al_str(nth(1n, e)) + " is not supported in a newtype header")
        );
      } else {
        return xalT21aChkNoLenParam(xalAppendFast(tail(e), tail(stk)), tpSet);
      }
    } else {
      return xalT21aChkNoLenParam(cons(head(e), cons(tail(e), tail(stk))), tpSet);
    }
  } else {
    return xalT21aChkNoLenParam(tail(stk), tpSet);
  }
}

/** Builds a lowercase string set from a list of parameter symbols. */
// local
function xalT21aSymSet(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return xalT21aSymSet(tail(xs), mapPut(acc, stringDowncase(al_str(head(xs))), true));
  }
}

/** Strips a leading `!` uniqueness sigil from an affine newtype base type so Lean models its pure value. */
// local
function xalT21aStripAffineBase(base) {
  if ((symbolp(base) && (!(base === null)))) {
    const s = stringDowncase(al_str(base));
    if (((al_len(s) > 1n) &&
      (al_at(s, 0n) === 33n) &&
      al_truthy(xalT21aBangBaseP(al_sub(s, 1n, al_len(s)))))) {
      return stringToSymbol(al_sub(al_str(base), 1n, al_len(al_str(base))));
    } else {
      return base;
    }
  } else if ((pairp(base) &&
    al_truthy(xalProperListP(base)) &&
    symbolp(head(base)) &&
    (!(head(base) === null)))) {
    const s = stringDowncase(al_str(head(base)));
    if (((al_len(s) > 1n) &&
      (al_at(s, 0n) === 33n) &&
      al_truthy(xalT21aBangBaseP(al_sub(s, 1n, al_len(s)))))) {
      return cons(stringToSymbol(al_sub(al_str(head(base)), 1n, al_len(al_str(head(base))))), tail(base));
    } else {
      return base;
    }
  } else {
    return base;
  }
}

/**
 * Parses either a raw `(newtype hdr base [field])` or carrier `(struct hdr (field (__xa_ntbase base)))`
 * into `(cons t (vec name tparams hdr base field))`, or `(cons nil err)`.
 */
// local
/** @returns {XalRespair} */
function xalT21aParseDecl(f) {
  const cf = xalT21aCarrierField(f);
  const isCar = al_bool((!(cf === null)));
  const ln = xalProperListLen(f);
  if (((!al_truthy(isCar)) && (!((ln === 3n) || (ln === 4n))))) {
    return cons(null, "newtype: expected (newtype Name BaseType [field-name])");
  } else {
    const hdr = nth(1n, f);
    const base = (al_truthy(isCar) ? tail(cf) : nth(2n, f));
    const fld = (al_truthy(isCar) ? head(cf) : ((ln === 4n) ? nth(3n, f) : sym("val")));
    return xalT21aCheckDecl(hdr, base, fld);
  }
}

/** Validates parsed newtype components (header, base, field, no length params) and returns `(cons t decl-vec)`. */
// local
/** @returns {XalRespair} */
function xalT21aCheckDecl(hdr, base, fld) {
  return xalLetOk(
    hp(xalT21aChkHdr(hdr))(
      _b(xalT21aChkBase(base)),
      _f(xalT21aChkField(fld)),
      _l(xalT21aChkNoLenParam([base], xalT21aSymSet(tail(hp), new Map())))
    ),
    cons(true, [head(hp), tail(hp), hdr, xalT21aStripAffineBase(base), fld])
  );
}

/** Strips refinement wrapper `(Base binder pred ...)` to inspect the head type symbol. */
// local
function xalT21aUnrefine(base) {
  if (al_truthy(xalT12RefineFormP(base, null))) {
    return head(base);
  } else {
    return base;
  }
}

/** Walks local newtype chains to detect cyclic declarations. */
// local
/** @param {string} nm @param {ReadonlyMap<string, unknown>} ntmap @param {readonly string[]} vis @returns {XalRespair} */
function xalT21aCheckCycleOne(nm, ntmap, vis) {
  if (al_truthy(member(nm, vis))) {
    return cons(null, ("newtype: cyclic newtype definition " + stringJoin(reverse(cons(nm, vis)), " -> ")));
  } else {
    const d = (ntmap.get(nm) ?? null);
    const base = xalT21aUnrefine(al_at(d, 3n));
    const bhead = ((symbolp(base) && (!(base === null))) ? stringDowncase(al_str(base)) : ((pairp(base) && symbolp(head(base)) && (!(head(base) === null))) ? stringDowncase(al_str(head(base))) : ""));
    if (((al_len(bhead) > 0n) && ntmap.has(bhead))) {
      return xalT21aCheckCycleOne(bhead, ntmap, cons(nm, vis));
    } else {
      return cons(true, base);
    }
  }
}

/** Checks every declared newtype in `names` for cycles. */
// local
/** @returns {XalRespair} */
function xalT21aCheckCycles(names, ntmap) {
  if ((names === null)) {
    return cons(true, true);
  } else {
    return xalLetOk(
      (_ok(xalT21aCheckCycleOne(head(names), ntmap, null)))(),
      xalT21aCheckCycles(tail(names), ntmap)
    );
  }
}

/** Strips `&` or `!` from a type naming a declared newtype in `ntmap` (parameter/return annotations). */
// local
function xalT21aEraseNtType(ty, ntmap) {
  if ((symbolp(ty) && (!(ty === null)))) {
    const s = stringDowncase(al_str(ty));
    if (((al_len(s) > 1n) &&
      ((al_at(s, 0n) === 38n) || (al_at(s, 0n) === 33n)) &&
      ntmap.has(al_sub(s, 1n, al_len(s))))) {
      return stringToSymbol(al_sub(al_str(ty), 1n, al_len(al_str(ty))));
    } else {
      return ty;
    }
  } else if ((pairp(ty) && al_truthy(xalProperListP(ty)))) {
    const hd = head(ty);
    if ((symbolp(hd) && (!(hd === null)))) {
      const s = stringDowncase(al_str(hd));
      if (((al_len(s) > 1n) &&
        ((al_at(s, 0n) === 38n) || (al_at(s, 0n) === 33n)) &&
        ntmap.has(al_sub(s, 1n, al_len(s))))) {
        return cons(
          stringToSymbol(al_sub(al_str(hd), 1n, al_len(al_str(hd)))),
          xalT21aEraseNtTypes(tail(ty), ntmap, null)
        );
      } else {
        return cons(hd, xalT21aEraseNtTypes(tail(ty), ntmap, null));
      }
    } else {
      return ty;
    }
  } else {
    return ty;
  }
}

/** Maps `xal-t21a-erase-nt-type` over a list of type expressions. */
// local
function xalT21aEraseNtTypes(xs, ntmap, acc) {
  if ((!pairp(xs))) {
    return reverse(acc);
  } else {
    return xalT21aEraseNtTypes(tail(xs), ntmap, cons(xalT21aEraseNtType(head(xs), ntmap), acc));
  }
}

/** Erases `&N`/`!N` in a `def`/`def-` parameter list. */
// local
function xalT21aEraseParams(ps, ntmap, acc) {
  if ((!pairp(ps))) {
    return xalT18cLeanRevTail(acc, ps);
  } else {
    const p = head(ps);
    return xalT21aEraseParams(tail(ps), ntmap, cons(
      (
        (pairp(p) && pairp(tail(p)))
          ? cons(head(p), cons(xalT21aEraseNtType(head(tail(p)), ntmap), tail(tail(p))))
          : p
      ),
      acc
    ));
  }
}

/** Erases `&N`/`!N` in a `def`/`def-` return type annotation. */
// local
function xalT21aEraseRet(rest, ntmap) {
  if ((pairp(rest) &&
    symbolp(head(rest)) &&
    al_equal(stringDowncase(al_str(head(rest))), "->") &&
    pairp(tail(rest)))) {
    return cons(head(rest), cons(xalT21aEraseNtType(head(tail(rest)), ntmap), tail(tail(rest))));
  } else {
    return rest;
  }
}

/** Applies `&N`/`!N` erasure to one sibling `def`/`def-` form when newtypes exist in scope. */
// local
function xalT21aEraseForm(f, ntmap) {
  if ((al_len(ntmap) === 0n)) {
    return f;
  } else if ((!(pairp(f) &&
    al_truthy(xalProperListP(f)) &&
    symbolp(head(f)) &&
    (!(head(f) === null)) &&
    pairp(tail(f))))) {
    return f;
  } else {
    const h = stringDowncase(al_str(head(f)));
    if (((al_equal(h, "def") ||
        al_equal(h, "def-") ||
        al_equal(h, "defun") ||
        al_equal(h, "defun-local")) &&
      pairp(tail(tail(f))))) {
      return cons(
        head(f),
        cons(
          head(tail(f)),
          cons(xalT21aEraseParams(nth(2n, f), ntmap, null), xalT21aEraseRet(tail(tail(tail(f))), ntmap))
        )
      );
    } else {
      return f;
    }
  }
}

/** First pass over a scope collecting and validating every newtype / carrier declaration. */
// local
/** @returns {XalRespair} */
function xalT21aCollectScope(forms, aliases, ntmap, order) {
  if ((!pairp(forms))) {
    return cons(true, [ntmap, reverse(order)]);
  } else {
    const f = head(forms);
    if ((al_truthy(xalT21aRawHeadP(f, aliases)) || al_truthy(xalT21aCarrierP(f)))) {
      return xalLetOk(
        d(xalT21aParseDecl(f))(),
        (() => {
          const nlow = stringDowncase(al_str(al_at(d, 0n)));
          return xalT21aCollectScope(tail(forms), aliases, mapPut(ntmap, nlow, d), cons(nlow, order));
        })()
      );
    } else {
      return xalT21aCollectScope(tail(forms), aliases, ntmap, order);
    }
  }
}

/** Second pass over a scope rewriting each newtype into its canonical carrier `(struct hdr (fld (__xa_ntbase base)))`. */
// local
/** @returns {XalRespair} */
function xalT21aRewriteScope(forms, aliases, ntmap, acc) {
  if ((!pairp(forms))) {
    return cons(true, reverse(acc));
  } else {
    const f = head(forms);
    if ((al_truthy(xalT21aRawHeadP(f, aliases)) || al_truthy(xalT21aCarrierP(f)))) {
      return xalLetOk(
        d(xalT21aParseDecl(f))(),
        (() => {
          const carrier = [sym("struct"), al_at(d, 2n), [al_at(d, 4n), [stringToSymbol("__xa_ntbase"), al_at(d, 3n)]]];
          return xalT21aRewriteScope(tail(forms), aliases, ntmap, cons(carrier, acc));
        })()
      );
    } else if ((pairp(f) && al_truthy(xalProperListP(f)) && al_eq(head(f), sym("module")) && pairp(tail(f)))) {
      return xalLetOk(
        (mb2(xalT21aDesugarScope(tail(tail(f)), xalT21aMacroAliases(tail(tail(f)), aliases))))(),
        xalT21aRewriteScope(tail(forms), aliases, ntmap, cons(cons(sym("module"), cons(head(tail(f)), mb2)), acc))
      );
    } else if ((pairp(f) &&
      al_truthy(xalProperListP(f)) &&
      symbolp(head(f)) &&
      al_equal(stringDowncase(al_str(head(f))), "__xa_newtype_meta"))) {
      return xalT21aRewriteScope(tail(forms), aliases, ntmap, acc);
    } else {
      return xalT21aRewriteScope(tail(forms), aliases, ntmap, cons(xalT21aEraseForm(f, ntmap), acc));
    }
  }
}

/** Normalizes all newtype declarations and carriers within one scope (top-level or module body). */
// local
/** @returns {XalRespair} */
function xalT21aDesugarScope(forms, aliases) {
  return xalLetOk(
    (col(xalT21aCollectScope(forms, aliases, new Map(), null)))(_cyc(xalT21aCheckCycles(al_at(col, 1n), al_at(col, 0n)))),
    xalT21aRewriteScope(forms, aliases, al_at(col, 0n), null)
  );
}

/** Top-level Wave-T21 Pillar A normalization pass for alien-lean: fast-paths when no newtype or carrier is present. */
/** @returns {XalRespair} */
function xalT21aDesugar(forms) {
  const aliases = xalT21aMacroAliases(forms, new Map());
  if ((!(al_truthy(xalT21aPresentP(forms, aliases))))) {
    return cons(true, forms);
  } else {
    return xalT21aDesugarScope(forms, aliases);
  }
}

/** Extracts `(vec acc-sym binder preds)` from a refined newtype carrier `(struct Name (fld (__xa_ntbase (Base b p ...))))`. */
// local
function xalT21aCollectNtRefsLoop(forms, amap, tmap, acc) {
  if ((!pairp(forms))) {
    return acc;
  } else {
    const f = head(forms);
    const cf = xalT21aCarrierField(f);
    if ((cf === null)) {
      return xalT21aCollectNtRefsLoop(tail(forms), amap, tmap, acc);
    } else {
      const hdr = xalParseTypeHeader(head(tail(f)));
      if (((hdr === null) || (!(al_at(hdr, 1n) === null)))) {
        return xalT21aCollectNtRefsLoop(tail(forms), amap, tmap, acc);
      } else {
        const sn = al_at(hdr, 0n);
        const fld = head(cf);
        const base = tail(cf);
        const r = xalT12RwFieldType(base, amap, tmap);
        if (((al_at(r, 0n) === null) || (al_at(r, 2n) === null))) {
          return xalT21aCollectNtRefsLoop(tail(forms), amap, tmap, acc);
        } else {
          const accSym = xalStructOpSymGet(sn, fld);
          return xalT21aCollectNtRefsLoop(tail(forms), amap, tmap, mapPut(acc, sn, [accSym, al_at(r, 2n), al_at(r, 3n)]));
        }
      }
    }
  }
}

/** Attaches the map of refined newtype invariants under `'__xal_t21a_ntrefs` in `amap` for `xal-t12-pass-decls`. */
function xalT21aWithNtrefs(forms, amap, tmap) {
  const ntrefs = xalT21aCollectNtRefsLoop(forms, amap, tmap, new Map());
  if ((al_len(ntrefs) === 0n)) {
    return amap;
  } else {
    return mapPut(amap, sym("__xal_t21a_ntrefs"), ntrefs);
  }
}

/** Rewrites a carrier field type `(__xa_ntbase Base)` via `xal-t12-rw-field-type`, preserving the `__xa_ntbase` wrapper. */
function xalT21aRwNtbase(ty, amap, tmap) {
  const r = xalT12RwFieldType(head(tail(ty)), amap, tmap);
  if ((al_at(r, 0n) === null)) {
    return r;
  } else {
    return [sym("ok"), [stringToSymbol("__xa_ntbase"), al_at(r, 1n)], al_at(r, 2n), al_at(r, 3n)];
  }
}

/**
 * Propagates a refined newtype's invariant onto a struct/ADT field typed `Port` or `(? Port)`.
 * Returns `(vec 'ok ty b preds)` when `ty` names a refined newtype in `amap`, or nil otherwise.
 */
function xalT21aFieldNtref(ty, amap, b) {
  const ntrefs = ((amap === null) ? null : al_map_get_or(amap, sym("__xal_t21a_ntrefs"), null));
  if ((ntrefs === null)) {
    return null;
  } else if ((symbolp(ty) && ntrefs.has(ty))) {
    const ent = (ntrefs.get(ty) ?? null);
    return [sym("ok"), ty, b, xalT12SubstList(al_at(ent, 2n), al_at(ent, 1n), [al_at(ent, 0n), b], null)];
  } else if ((pairp(ty) &&
    al_truthy(xalProperListP(ty)) &&
    (xalProperListLen(ty) === 2n) &&
    symbolp(head(ty)) &&
    al_equal(stringDowncase(al_str(head(ty))), "?") &&
    symbolp(head(tail(ty))) &&
    ntrefs.has(head(tail(ty))))) {
    const ent = (ntrefs.get(head(tail(ty))) ?? null);
    const ps = xalT12SubstList(al_at(ent, 2n), al_at(ent, 1n), [al_at(ent, 0n), b], null);
    return [sym("ok"), ty, b, [[sym("if"), [sym("null"), b], true, xalT12Conj(ps)]]];
  } else {
    return null;
  }
}

/**
 * Parses a 1-field newtype carrier `(struct sn (fld (__xa_ntbase base)))` into an 8-slot `srec` whose slot 7
 * marks it as a newtype holding `(cons base nil)` (resolved to `(cons erased-base guard-pred)` once `smap` is built).
 */
function xalT21aParseNtStruct(sn, raw, tparams, eparams, allParams) {
  if ((pairp(raw) &&
    (tail(raw) === null) &&
    pairp(head(raw)) &&
    al_truthy(xalProperListP(head(raw))) &&
    (xalProperListLen(head(raw)) === 2n) &&
    symbolp(head(head(raw))) &&
    (!(head(head(raw)) === null)) &&
    al_truthy(xalT21aNtbaseP(head(tail(head(raw))))))) {
    const fld = head(head(raw));
    const base = head(tail(head(tail(head(raw)))));
    return [sn, [fld], [base], true, tparams, eparams, allParams, cons(base, null)];
  } else {
    return null;
  }
}

/** True when a parsed struct descriptor `srec` represents a Wave-T21 Pillar A newtype. */
/** @returns {boolean} */
function xalT21aNtSrecP(srec) {
  return (vecp(srec) && (al_bool((al_len(srec) >= 8n)) && al_bool((!(al_at(srec, 7n) === null)))));
}

/** Follows a chain of newtype `srec`s in `smap` to obtain the final erased base type. */
// local
/** @param {bigint} depth */
function xalT21aErasedBase(ty, smap, depth) {
  if ((depth <= 0n)) {
    return ty;
  } else if ((symbolp(ty) &&
    (!(smap === null)) &&
    smap.has(ty) &&
    al_truthy(xalT21aNtSrecP((smap.get(ty) ?? null))))) {
    return xalT21aErasedBase(head(al_at((smap.get(ty) ?? null), 7n)), smap, al_wrap((depth - 1n)));
  } else if ((pairp(ty) &&
    al_truthy(xalProperListP(ty)) &&
    symbolp(head(ty)) &&
    (!(smap === null)) &&
    smap.has(head(ty)) &&
    al_truthy(xalT21aNtSrecP((smap.get(head(ty)) ?? null))))) {
    const sr = (smap.get(head(ty)) ?? null);
    const bt = head(al_at(sr, 7n));
    const tps = al_at(sr, 4n);
    if ((symbolp(bt) && (!(member(bt, tps) === null)))) {
      return sym("any");
    } else {
      return xalT21aErasedBase(bt, smap, al_wrap((depth - 1n)));
    }
  } else {
    return ty;
  }
}

/**
 * Resolves one newtype `srec`'s slot 7 to `(cons erased-base guard-pred-str)` using the full `smap`/`dmap`.
 * Uses `xal-aval-union-member-pred` so non-`any` bases (`bool`, `fn`, `struct`, `data`, unknown) never fall back to `true`.
 */
// local
function xalT21aResolveSrec(srec, smap, dmap) {
  if ((!al_truthy(xalT21aNtSrecP(srec)))) {
    return srec;
  } else {
    const tparams = al_at(srec, 4n);
    const rawB = head(al_at(srec, 7n));
    const eb = (
      (symbolp(rawB) && (!(member(rawB, tparams) === null)))
        ? sym("any")
        : xalT21aErasedBase(rawB, smap, 32n)
    );
    const tenvS = [smap, dmap, null, null, tparams];
    const gpStr = xalAvalUnionMemberPred(eb, tenvS);
    return [
      al_at(srec, 0n),
      al_at(srec, 1n),
      al_at(srec, 2n),
      al_at(srec, 3n),
      al_at(srec, 4n),
      al_at(srec, 5n),
      al_at(srec, 6n),
      cons(eb, gpStr)
    ];
  }
}

/** Updates every newtype `srec` in `smap` with its resolved `(erased-base . guard-pred)`. */
// local
function xalT21aResolveSmapLoop(ks, smap0, dmap, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    return xalT21aResolveSmapLoop(tail(ks), smap0, dmap, mapPut(acc, k, xalT21aResolveSrec((smap0.get(k) ?? null), smap0, dmap)));
  }
}

/** Updates every newtype `(cons 'struct srec)` entry in `tdecls` to match the resolved `smap`. */
// local
function xalT21aResolveTdeclsLoop(tdecls, smap, acc) {
  if ((tdecls === null)) {
    return reverse(acc);
  } else {
    const td = head(tdecls);
    return xalT21aResolveTdeclsLoop(tail(tdecls), smap, cons(
      (
        (al_eq(head(td), sym("struct")) && al_truthy(xalT21aNtSrecP(tail(td))))
          ? cons(sym("struct"), (smap.get(al_at(tail(td), 0n)) ?? null))
          : td
      ),
      acc
    ));
  }
}

/** Resolves all newtype `srec`s in `(values tdecls tenv)` after `xal-collect-parsed-loop`. */
function xalT21aResolveTenv(tdecls, tenv0) {
  const smap0 = al_at(tenv0, 0n);
  const dmap = al_at(tenv0, 1n);
  const smap1 = xalT21aResolveSmapLoop(mapKeys(smap0), smap0, dmap, new Map());
  const tdecls1 = xalT21aResolveTdeclsLoop(tdecls, smap1, null);
  const tenv1 = [smap1, dmap, al_at(tenv0, 2n), al_at(tenv0, 3n)];
  return [tdecls1, tenv1];
}

/** Returns the erased-base `AVal -> Bool` guard predicate for a newtype `srec` (never `aIsRawStruct`/`aIsBoxedStruct`). */
/** @returns {string} */
function xalT21aNtGuardPred(srec) {
  const info = al_at(srec, 7n);
  if ((pairp(info) && stringp(tail(info)))) {
    return tail(info);
  } else {
    return "(aIsUnmodelledTag \"unknown\")";
  }
}

/** True when internal kind `k` denotes a declared Wave-T21A newtype `(list 'struct Name nil)` in `smap`. */
/** @returns {boolean} */
function xalT21aNtKindP(k, smap) {
  return (
    pairp(k)
      ? (
        al_eq(head(k), sym("struct"))
          ? (
            pairp(tail(k))
              ? (
                (!(smap === null))
                  ? (smap.has(head(tail(k))) ? xalT21aNtSrecP((smap.get(head(tail(k))) ?? null)) : null)
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Builds the type environment for translating a refined ADT variant field predicate over a newtype `base`. */
function xalT21aRefTenv(base, smap, dmap) {
  return [
    smap,
    dmap,
    null,
    (
      al_truthy(xalT21aNtKindP(base, smap))
        ? xalRegStructOps((smap.get(head(tail(base))) ?? null), new Map())
        : null
    )
  ];
}

/**
 * Emits the erased untyped `AVal` helper definitions (`make_<n>`, `<n>_p`, `<n>_<field>`, `<n>_with_<field>`)
 * for a newtype `srec`, using guarded identities and the erased base's representation predicate (zero `AVal.rawStruct`).
 */
/** @returns {string} */
function xalT21aEmitNtAval(srec, smap, dmap) {
  const sn = al_at(srec, 0n);
  const fld = head(al_at(srec, 1n));
  const tparams = al_at(srec, 4n);
  const info = al_at(srec, 7n);
  const eb = (pairp(info) ? head(info) : head(al_at(srec, 2n)));
  const tenvS = [smap, dmap, null, null, tparams];
  const mkLname = xalLeanIdent(xalStructOpSymMake(sn));
  const pLname = xalLeanIdent(xalStructOpSymPred(sn));
  const aLname = xalLeanIdent(xalStructOpSymGet(sn, fld));
  const uLname = xalLeanIdent(xalStructOpSymSet(sn, fld));
  const fvar = xalLeanVar(fld);
  const mkBody = xalAvalWrapValGuard(eb, fvar, fvar, tenvS, null);
  const accBody = xalAvalWrapValGuard(eb, "v", "v", tenvS, null);
  const uInner = xalAvalWrapValGuard(eb, "nv", "nv", tenvS, null);
  const uBody = xalAvalWrapValGuard(eb, "v", uInner, tenvS, null);
  const vParam = (al_equal(uBody, uInner) ? "(_v : AVal)" : "(v : AVal)");
  const gpred = xalAvalUnionMemberPred(eb, tenvS);
  const mkDef = ("@[simp] def " + mkLname + " (" + fvar + " : AVal) : AVal := " + mkBody + "\n");
  const pDef = (
    al_equal(gpred, "(fun _ => true)")
      ? ("@[simp] def " + pLname + " (_v : AVal) : AVal := aTrue\n")
      : ("@[simp] def " + pLname + " (v : AVal) : AVal := if " + gpred + " v then aTrue else AVal.nil\n")
  );
  const aDef = ("@[simp] def " + aLname + " (v : AVal) : AVal := " + accBody + "\n");
  const uDef = ("@[simp] def " + uLname + " " + vParam + " (nv : AVal) : AVal := " + uBody + "\n");
  return (mkDef + pDef + aDef + uDef + "\n");
}

/** True when `k` is the kind of a non-generic newtype `(struct N nil)` declared in `smap`. */
// local
/** @returns {boolean} */
function xalT21aNtMonoKindP(k, smap) {
  return (
    al_truthy(xalT21aNtKindP(k, smap))
      ? (pairp(tail(tail(k))) && al_bool((nth(2n, k) === null)))
      : null
  );
}

/**
 * Peels a newtype chain (`A` over `UserId` over `i64`) down to its erased base: `(cons base-kind field-read-text)`,
 * reading one field per link (`((x).val).val`); nil for a non-newtype kind or a chain deeper than `depth`.
 */
// local
/** @param {bigint} depth */
function xalT21aNtPeel(k, s, smap, dmap, depth) {
  if ((depth <= 0n)) {
    return null;
  } else if ((!(al_truthy(xalT21aNtMonoKindP(k, smap))))) {
    return null;
  } else {
    const sr = (smap.get(head(tail(k))) ?? null);
    const fk = (pairp(al_at(sr, 2n)) ? xalTypeKind(head(al_at(sr, 2n)), smap, dmap) : null);
    const s1 = ("(" + s + ")." + xalLeanIdent(head(al_at(sr, 1n))));
    if ((fk === null)) {
      return null;
    } else if (al_truthy(xalT21aNtMonoKindP(fk, smap))) {
      return xalT21aNtPeel(fk, s1, smap, dmap, al_wrap((depth - 1n)));
    } else {
      return cons(fk, s1);
    }
  }
}

/** Erased base kind of the non-generic newtype kind `k` (`'int` for `UserId` over `i64`, also through a chain), or nil. */
function xalT21aNtBaseKind(k, smap, dmap) {
  const r = xalT21aNtPeel(k, "x", smap, dmap, 16n);
  if ((r === null)) {
    return null;
  } else {
    return head(r);
  }
}

/**
 * True when `op` compares two values of the one newtype kind `k` faithfully: comparing the peeled erased bases is
 * equality of the values, which `=` models for an `i64` base and `equal` for an `i64` or `str` base (a `bool` base
 * is excluded: an erased `bool` accepts any truthy value, which Lean `Bool` cannot represent).
 */
/** @returns {boolean} */
function xalT21aNtCmpKindP(op, k, tenv) {
  const bk = xalT21aNtBaseKind(k, xalTenvSmap(tenv), xalTenvDmap(tenv));
  if ((bk === null)) {
    return null;
  } else if (al_eq(op, sym("="))) {
    return al_eq(bk, sym("int"));
  } else if (al_eq(op, sym("equal"))) {
    return (al_eq(bk, sym("int")) || al_eq(bk, sym("str")));
  } else {
    return null;
  }
}

/**
 * True when the inner kind of a typed `(? N)` is an unrefined non-generic newtype over a symbol-named `i64`, `str`
 * or `sym` base, so `Option N` models it exactly (a refined base keeps failing closed).
 */
/** @returns {boolean} */
function xalT21aNtOptInnerP(ik, smap) {
  return (
    al_truthy(xalT21aNtKindP(ik, smap))
      ? (
        pairp(tail(tail(ik)))
          ? (
            (nth(2n, ik) === null)
              ? (() => {
                const info = al_at((smap.get(head(tail(ik))) ?? null), 7n);
                return (
                  pairp(info)
                    ? (
                      symbolp(head(info))
                        ? (
                          (!(head(info) === null))
                            ? (() => {
                              const sk = xalScalarKind(head(info));
                              return (al_eq(sk, sym("int")) || (al_eq(sk, sym("str")) || al_eq(sk, sym("sym"))));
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

/** Newtype name symbol whose `<n>-p` predicate is `hd`, or nil. */
function xalT21aPredNt(hd, smap) {
  const s = ((symbolp(hd) && (!(hd === null))) ? al_str(hd) : "");
  const n = al_len(s);
  if (((n < 3n) || (smap === null) || (!(al_equal(al_sub(s, al_wrap((n - 2n)), n), "-p"))))) {
    return null;
  } else {
    const nm = stringToSymbol(al_sub(s, 0n, al_wrap((n - 2n))));
    if ((smap.has(nm) &&
      al_truthy(xalT21aNtSrecP((smap.get(nm) ?? null))) &&
      al_equal(al_str(xalStructOpSymPred(nm)), s))) {
      return nm;
    } else {
      return null;
    }
  }
}

/**
 * Typed `(<n>-p e)` with `e` statically of newtype kind `N` (never `(? N)` or a union): the erased representation
 * test always holds for a guarded `N`, so the result is `true`, applied to the translated operand so Lean still
 * elaborates every obligation inside `e` (a callee's `requires`); any other operand fails closed (nil).
 */
function xalT21aTypedPred(nm, args, vt, tsigs, tenv) {
  if ((!(pairp(args) && (tail(args) === null)))) {
    return null;
  } else {
    const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, null);
    if (((!(r === null)) &&
      al_truthy(xalT21aNtKindP(head(r), xalTenvSmap(tenv))) &&
      pairp(tail(tail(head(r)))) &&
      (nth(2n, head(r)) === null) &&
      al_equal(al_str(head(tail(head(r)))), al_str(nm)))) {
      return cons(sym("bool"), ("((fun (_ : " + xalKindLeanType(head(r)) + ") => true) " + tail(r) + ")"));
    } else {
      return null;
    }
  }
}

/**
 * Operand text of a comparison: a newtype-kind operand is read down to its erased base through every chain link
 * (`((a).val).val`), so Lean compares base values that `omega` and `simp` see directly; other kinds are unchanged.
 */
/** @returns {string} */
function xalT21aNtCmpTerm(k, s, tenv) {
  const r = xalT21aNtPeel(k, s, xalTenvSmap(tenv), xalTenvDmap(tenv), 16n);
  if ((r === null)) {
    return s;
  } else {
    return tail(r);
  }
}

