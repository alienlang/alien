// [Alien pure view (js) | 67 fns, 0 structs | 0 effectful]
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
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}

/** True when any element of `xs` satisfies `xal-t9c-dynamic-ann-p`. */
// local
/** @param {unknown} xs @returns {boolean} */
function xalT9cAnyCompatListP(xs) {
  if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xalT9cDynamicAnnP(head(xs)))) {
    return true;
  } else {
    return xalT9cAnyCompatListP(tail(xs));
  }
}

/** Identifies dynamic slots for the tag-only fallback. xat9-audit checks structural compatibility first. */
// local
/** @param {unknown} ann @returns {boolean} */
function xalT9cDynamicAnnP(ann) {
  if ((symbolp(ann) && (!(ann === null)) && al_equal(stringDowncase(al_str(ann)), "any"))) {
    return true;
  } else if ((!(pairp(ann) && al_truthy(xalProperListP(ann)) && symbolp(head(ann)) && (!(head(ann) === null))))) {
    return null;
  } else {
    const h = stringDowncase(al_str(head(ann)));
    const n = xalProperListLen(ann);
    if (((n === 2n) &&
      (al_equal(h, "list") || al_equal(h, "vec") || al_equal(h, "pvec") || al_equal(h, "?")))) {
      return xalT9cDynamicAnnP(nth(1n, ann));
    } else if (((n === 3n) && al_equal(h, "vec") && numberp(nth(2n, ann)))) {
      return xalT9cDynamicAnnP(nth(1n, ann));
    } else if (((n === 3n) && (al_equal(h, "pair") || al_equal(h, "map")))) {
      return (al_truthy(xalT9cDynamicAnnP(nth(1n, ann))) ? xalT9cDynamicAnnP(nth(2n, ann)) : null);
    } else if (((n >= 3n) && (al_equal(h, "fn") || al_equal(h, "function")))) {
      return xalT9cDynamicAnnP(nth(2n, ann));
    } else if (al_equal(h, "or")) {
      return xalT9cAnyCompatListP(tail(ann));
    } else {
      return null;
    }
  }
}

/** True when `ann` is `any` or `(map K V)` whose value type `V` is `any`-compatible. */
// local
/** @param {unknown} ann @returns {boolean} */
function xalT9cMapValAnyP(ann) {
  if ((ann === null)) {
    return true;
  } else if (al_truthy(xalT9cDynamicAnnP(ann))) {
    return true;
  } else if ((pairp(ann) &&
    al_truthy(xalProperListP(ann)) &&
    (xalProperListLen(ann) === 3n) &&
    symbolp(head(ann)) &&
    al_equal(stringDowncase(al_str(head(ann))), "map"))) {
    return xalT9cDynamicAnnP(nth(2n, ann));
  } else {
    return null;
  }
}

/** True when every non-`any`-compatible typed parameter in `ps` has a known inferred argument type in `atys`. */
// local
/** @param {readonly unknown[]} ps @param {readonly unknown[]} atys @returns {boolean} */
function xalT9cPsigAllKnownP(ps, atys) {
  if (((!pairp(ps)) || (!pairp(atys)))) {
    return true;
  } else if (((!(tail(head(ps)) === null)) &&
    (!al_truthy(xalT9cDynamicAnnP(tail(head(ps))))) &&
    (head(atys) === null))) {
    return null;
  } else {
    return xalT9cPsigAllKnownP(tail(ps), tail(atys));
  }
}

/**
 * Inside a generic body, checks non-receiver parameters of a trait method call against caller type variables
 * after substituting the solved receiver type `rsub`.
 */
// local
/** @param {unknown} tps @param {readonly unknown[]} atys @param {string} tvlow @param {ReadonlyMap<string, unknown>} rsub @param {readonly unknown[]} ctx @param {string} hn @returns {[boolean, unknown]} */
function xalT9cCheckTraitNonrecv(tps, atys, tvlow, rsub, ctx, hn) {
  if (((!pairp(tps)) || (atys === null))) {
    return cons(true, true);
  } else {
    const pty = nth(1n, head(tps));
    if ((symbolp(pty) && (!(pty === null)) && al_equal(stringDowncase(al_str(pty)), tvlow))) {
      return xalT9cCheckTraitNonrecv(tail(tps), tail(atys), tvlow, rsub, ctx, hn);
    } else {
      const spty = xalT9cSubst(pty, rsub);
      const dty = xalT9cTyOf(spty, al_at(ctx, 5n), al_at(ctx, 7n));
      const aty = head(atys);
      if (((!(pty === null)) &&
        (!al_truthy(xalT9cAnyAnnP(pty))) &&
        al_truthy(xalT9cTyMentionsCallerTvP(aty, al_at(ctx, 5n))) &&
        (!((!(dty === null)) && al_truthy(xalT9cTyCompatP(dty, aty)))))) {
        return cons(
          null,
          ("Trait error: an argument to trait method " + hn + " of a caller type variable does not have its declared type inside a constrained generic")
        );
      } else {
        return xalT9cCheckTraitNonrecv(tail(tps), tail(atys), tvlow, rsub, ctx, hn);
      }
    }
  }
}

/**
 * Inside a generic body, checks every concrete (non-type-variable) parameter of a constrained generic call so a
 * caller type variable cannot be passed where the callee declares a concrete type like `i64`.
 */
// local
/** @param {unknown} ps @param {readonly unknown[]} atys @param {ReadonlyMap<string, unknown>} tvset @param {readonly unknown[]} ctx @param {string} hn @returns {[boolean, unknown]} */
function xalT9cCheckGenNonvar(ps, atys, tvset, ctx, hn) {
  if (((!pairp(ps)) || (atys === null))) {
    return cons(true, true);
  } else {
    const p = head(ps);
    const pty = (
      (pairp(p) &&
        al_truthy(xalProperListP(p)) &&
        al_truthy((() => {
          const n = xalProperListLen(p);
          return (al_bool((n === 2n)) || al_bool((n === 3n)));
        })()))
        ? nth(1n, p)
        : null
    );
    if (((pty === null) ||
      al_truthy(xalT9cDynamicAnnP(xat9ExpandAnn(pty, al_at(ctx, 9n), new Map()))) ||
      al_truthy(xalT9cTyMentionsTvP(pty, tvset)))) {
      return xalT9cCheckGenNonvar(tail(ps), tail(atys), tvset, ctx, hn);
    } else {
      const dty = xalT9cTyOf(pty, new Map(), al_at(ctx, 7n));
      const aty = head(atys);
      if ((al_truthy(xalT9cTyMentionsCallerTvP(aty, al_at(ctx, 5n))) &&
        (!((!(dty === null)) && al_truthy(xalT9cTyCompatP(dty, aty)))))) {
        return cons(
          null,
          ("Trait error: an argument to generic " + hn + " of a caller type variable does not have its declared type inside a constrained generic")
        );
      } else {
        return xalT9cCheckGenNonvar(tail(ps), tail(atys), tvset, ctx, hn);
      }
    }
  }
}

/** Union of two caller-TV string lists without duplicates. */
// local
/** @param {readonly string[]} a @param {readonly string[]} b @returns {readonly string[]} */
function xalT9cTvsUnion(a, b) {
  if ((a === null)) {
    return b;
  } else if (al_truthy(xalT9cStrMemP(head(a), b))) {
    return xalT9cTvsUnion(tail(a), b);
  } else {
    return xalT9cTvsUnion(tail(a), cons(head(a), b));
  }
}

/** True when every caller TV name in `xs` appears in `allowed`. */
// local
/** @param {readonly string[]} xs @param {readonly string[]} allowed @returns {boolean} */
function xalT9cStrSubsetP(xs, allowed) {
  if ((xs === null)) {
    return true;
  } else if ((!(al_truthy(xalT9cStrMemP(head(xs), allowed))))) {
    return null;
  } else {
    return xalT9cStrSubsetP(tail(xs), allowed);
  }
}

/** Collects all caller type variable names from `tvmap` mentioned anywhere in type annotation `ann`. */
// local
/** @param {unknown} ann @param {ReadonlyMap<string, unknown>} tvmap @param {readonly string[]} acc @returns {readonly string[]} */
function xalT9cAnnTvs(ann, tvmap, acc) {
  if ((symbolp(ann) && (!(ann === null)))) {
    const low = stringDowncase(al_str(ann));
    if ((tvmap.has(low) && (!(al_truthy(xalT9cStrMemP(low, acc)))))) {
      return cons(low, acc);
    } else {
      return acc;
    }
  } else if (pairp(ann)) {
    return xalT9cAnnTvs(tail(ann), tvmap, xalT9cAnnTvs(head(ann), tvmap, acc));
  } else {
    return acc;
  }
}

/** Extracts declared parameter annotation (or nil if untyped) from one parameter form. */
// local
/** @param {unknown} p @returns {unknown} */
function xalT9cRawParamAnn(p) {
  if ((pairp(p) &&
    al_truthy(xalProperListP(p)) &&
    al_truthy((() => {
      const n = xalProperListLen(p);
      return (al_bool((n === 2n)) || al_bool((n === 3n)));
    })()) &&
    symbolp(head(p)) &&
    (!(head(p) === null)))) {
    return nth(1n, p);
  } else {
    return null;
  }
}

/** Extracts the binder symbol from a plain or typed parameter/binding form, or nil. */
// local
/** @param {unknown} p @returns {unknown} */
function xalT9cRawBinderSym(p) {
  if ((pairp(p) && symbolp(head(p)) && (!(head(p) === null)))) {
    return head(p);
  } else if ((symbolp(p) && (!(p === null)))) {
    return p;
  } else {
    return null;
  }
}

/** Seeds caller-TV environment from generic parameter list `ps`. */
// local
/** @param {unknown} ps @param {ReadonlyMap<string, unknown>} tvmap @param {ReadonlyMap<string, unknown>} acc @returns {ReadonlyMap<string, unknown>} */
function xalT9cRawParamTvenv(ps, tvmap, acc) {
  if ((!pairp(ps))) {
    return acc;
  } else {
    const p = head(ps);
    const ann = xalT9cRawParamAnn(p);
    const tvs = ((ann === null) ? null : xalT9cAnnTvs(ann, tvmap, null));
    return xalT9cRawParamTvenv(tail(ps), tvmap, (
      ((!(tvs === null)) && pairp(p) && symbolp(head(p)))
        ? mapPut(acc, stringDowncase(al_str(head(p))), tvs)
        : acc
    ));
  }
}

/** Seeds known-concrete (non-TV, non-`any`) parameter names from generic parameter list `ps`. */
// local
/** @param {unknown} ps @param {ReadonlyMap<string, unknown>} tvmap @param {ReadonlyMap<string, boolean>} acc @returns {ReadonlyMap<string, boolean>} */
function xalT9cRawParamCenv(ps, tvmap, acc) {
  if ((!pairp(ps))) {
    return acc;
  } else {
    const p = head(ps);
    const nm = xalT9cRawBinderSym(p);
    const ann = xalT9cRawParamAnn(p);
    const conc = (
      al_bool((!(nm === null))) &&
      (
        al_bool((!(ann === null))) &&
        (
          al_bool((!al_truthy(xalT9cDynamicAnnP(ann)))) &&
          al_bool((xalT9cAnnTvs(ann, tvmap, null) === null))
        )
      )
    );
    return xalT9cRawParamCenv(tail(ps), tvmap, (al_truthy(conc) ? mapPut(acc, stringDowncase(al_str(nm)), true) : acc));
  }
}

/** Seeds `any`-valued map parameter names from generic parameter list `ps`. */
// local
/** @param {unknown} ps @param {ReadonlyMap<string, boolean>} acc @returns {ReadonlyMap<string, boolean>} */
function xalT9cRawParamAmaps(ps, acc) {
  if ((!pairp(ps))) {
    return acc;
  } else {
    const p = head(ps);
    const nm = xalT9cRawBinderSym(p);
    const ann = xalT9cRawParamAnn(p);
    return xalT9cRawParamAmaps(tail(ps), (
      ((!(nm === null)) && al_truthy(xalT9cMapValAnyP(ann)))
        ? mapPut(acc, stringDowncase(al_str(nm)), true)
        : acc
    ));
  }
}

/** Records lowercase local binder names from parameter list `ps` into `locs`. */
// local
/** @param {unknown} ps @param {ReadonlyMap<string, boolean>} locs @returns {ReadonlyMap<string, boolean>} */
function xalT9cRawAddLocs(ps, locs) {
  if ((!pairp(ps))) {
    return locs;
  } else {
    const nm = xalT9cRawBinderSym(head(ps));
    return xalT9cRawAddLocs(tail(ps), ((nm === null) ? locs : mapPut(locs, stringDowncase(al_str(nm)), true)));
  }
}

/** Removes parameter names in `ps` from environment map `env`. */
// local
/** @param {unknown} ps @param {ReadonlyMap<string, unknown>} env @returns {ReadonlyMap<string, unknown>} */
function xalT9cRawDropPs(ps, env) {
  if ((!pairp(ps))) {
    return env;
  } else {
    const nm = xalT9cRawBinderSym(head(ps));
    return xalT9cRawDropPs(tail(ps), ((nm === null) ? env : mapDel(env, stringDowncase(al_str(nm)))));
  }
}

/** Removes parameter names in `ps` from bool map `env`. */
// local
/** @param {unknown} ps @param {ReadonlyMap<string, boolean>} env @returns {ReadonlyMap<string, boolean>} */
function xalT9cRawDropPsB(ps, env) {
  if ((!pairp(ps))) {
    return env;
  } else {
    const nm = xalT9cRawBinderSym(head(ps));
    return xalT9cRawDropPsB(tail(ps), ((nm === null) ? env : mapDel(env, stringDowncase(al_str(nm)))));
  }
}

/** Tags pattern variables in `pat` with `stags` in `tvenv` (or removes them when `stags` is empty). */
// local
/** @param {unknown} pat @param {readonly string[]} stags @param {ReadonlyMap<string, unknown>} tvenv @returns {ReadonlyMap<string, unknown>} */
function xalT9cRawTagPat(pat, stags, tvenv) {
  if ((symbolp(pat) && (!(pat === null)) && (!(al_eq(pat, true))))) {
    const low = stringDowncase(al_str(pat));
    if ((al_equal(low, "_") || al_equal(low, "nil"))) {
      return tvenv;
    } else if ((stags === null)) {
      return mapDel(tvenv, low);
    } else {
      return mapPut(tvenv, low, stags);
    }
  } else if (pairp(pat)) {
    const hd = head(pat);
    if ((symbolp(hd) && (!(hd === null)) && (al_eq(hd, sym("quote")) || al_eq(hd, sym("or"))))) {
      if (al_eq(hd, sym("or"))) {
        return xalT9cRawTagPatList(tail(pat), stags, tvenv);
      } else {
        return tvenv;
      }
    } else {
      return xalT9cRawTagPatList(tail(pat), stags, tvenv);
    }
  } else {
    return tvenv;
  }
}

/** Tags every sub-pattern in `ps` with `stags`. */
// local
/** @param {unknown} ps @param {readonly string[]} stags @param {ReadonlyMap<string, unknown>} tvenv @returns {ReadonlyMap<string, unknown>} */
function xalT9cRawTagPatList(ps, stags, tvenv) {
  if ((!pairp(ps))) {
    return tvenv;
  } else {
    return xalT9cRawTagPatList(tail(ps), stags, xalT9cRawTagPat(head(ps), stags, tvenv));
  }
}

/** Records lowercase symbol names from pattern tree `pat` into `locs`. */
// local
/** @param {unknown} pat @param {ReadonlyMap<string, boolean>} locs @returns {ReadonlyMap<string, boolean>} */
function xalT9cRawPatLocs(pat, locs) {
  if ((symbolp(pat) && (!(pat === null)) && (!(al_eq(pat, true))))) {
    return mapPut(locs, stringDowncase(al_str(pat)), true);
  } else if (pairp(pat)) {
    return xalT9cRawPatLocs(tail(pat), xalT9cRawPatLocs(head(pat), locs));
  } else {
    return locs;
  }
}

/** Clears pattern variable names in `pat` from bool map `env`. */
// local
/** @param {unknown} pat @param {ReadonlyMap<string, boolean>} env @returns {ReadonlyMap<string, boolean>} */
function xalT9cRawPatDropB(pat, env) {
  if ((symbolp(pat) && (!(pat === null)) && (!(al_eq(pat, true))))) {
    return mapDel(env, stringDowncase(al_str(pat)));
  } else if (pairp(pat)) {
    return xalT9cRawPatDropB(tail(pat), xalT9cRawPatDropB(head(pat), env));
  } else {
    return env;
  }
}

/** Last element of proper non-empty list `xs`, or nil. */
// local
/** @param {unknown} xs @returns {unknown} */
function xalT9cRawLast(xs) {
  if ((!pairp(xs))) {
    return null;
  } else if ((tail(xs) === null)) {
    return head(xs);
  } else {
    return xalT9cRawLast(tail(xs));
  }
}

/** Total polymorphic builtins returning a fixed scalar type independent of operand type variables. */
// local
/** @param {string} hn @returns {boolean} */
function xalT9cPolyScalarP(hn) {
  return al_or(xat9LengthP(hn), () => al_or(xat9PredicateP(hn), () => al_equal(hn, "str")));
}

/** True when expression `e` evaluates to an `any`-valued map (`(map)`, `amaps` variable, or `put`/`del` over one). */
// local
/** @param {unknown} e @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @returns {boolean} */
function xalT9cAnyMapP(e, locs, amaps) {
  if ((symbolp(e) && (!(e === null)))) {
    return al_map_get_or(amaps, stringDowncase(al_str(e)), null);
  } else if ((!(pairp(e) && al_truthy(xalProperListP(e)) && symbolp(head(e)) && (!(head(e) === null))))) {
    return null;
  } else {
    const hn = stringDowncase(al_str(head(e)));
    if (locs.has(hn)) {
      return null;
    } else if ((al_equal(hn, "map") || al_equal(hn, "make-map"))) {
      return true;
    } else if (((al_equal(hn, "put") ||
        al_equal(hn, "map-put") ||
        al_equal(hn, "del") ||
        al_equal(hn, "map-del")) &&
      pairp(tail(e)))) {
      return xalT9cAnyMapP(head(tail(e)), locs, amaps);
    } else {
      return null;
    }
  }
}

/** True when `e` is a gradual map lookup (`get`/`map-get` on any map, or `get-or`/`map-get-or` on an `any`-valued map). */
// local
/** @param {unknown} e @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @returns {boolean} */
function xalT9cAnyMapGetP(e, locs, amaps) {
  if ((!(pairp(e) &&
    al_truthy(xalProperListP(e)) &&
    symbolp(head(e)) &&
    (!(head(e) === null)) &&
    pairp(tail(e))))) {
    return null;
  } else {
    const hn = stringDowncase(al_str(head(e)));
    return (
      (!locs.has(hn))
        ? (
          al_equal(hn, "get")
            ? true
            : (
              al_equal(hn, "map-get")
                ? true
                : (
                  (al_equal(hn, "get-or") || al_equal(hn, "map-get-or"))
                    ? xalT9cAnyMapP(head(tail(e)), locs, amaps)
                    : null
                )
            )
        )
        : null
    );
  }
}

/** Union of caller TVs across all expressions in list `es`. */
// local
/** @param {unknown} es @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {readonly unknown[]} ctx @param {readonly string[]} acc @returns {readonly string[]} */
function xalT9cTvsItems(es, tvenv, locs, amaps, ctx, acc) {
  if ((!pairp(es))) {
    return acc;
  } else {
    return xalT9cTvsItems(tail(es), tvenv, locs, amaps, ctx, xalT9cTvsUnion(xalT9cTvsOf(head(es), tvenv, locs, amaps, ctx), acc));
  }
}

/** Union of caller TVs across every `cond` clause's result expression. */
// local
/** @param {unknown} cls @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {readonly unknown[]} ctx @param {readonly string[]} acc @returns {readonly string[]} */
function xalT9cTvsCond(cls, tvenv, locs, amaps, ctx, acc) {
  if ((!pairp(cls))) {
    return acc;
  } else {
    const c = head(cls);
    const r = ((pairp(c) && al_truthy(xalProperListP(c))) ? xalT9cRawLast(c) : null);
    return xalT9cTvsCond(tail(cls), tvenv, locs, amaps, ctx, ((r === null) ? acc : xalT9cTvsUnion(xalT9cTvsOf(r, tvenv, locs, amaps, ctx), acc)));
  }
}

/** Union of caller TVs across every `case` clause's body result. */
// local
/** @param {unknown} cls @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {readonly unknown[]} ctx @param {readonly string[]} acc @returns {readonly string[]} */
function xalT9cTvsCase(cls, tvenv, locs, amaps, ctx, acc) {
  if ((!pairp(cls))) {
    return acc;
  } else {
    const c = head(cls);
    const r = ((pairp(c) && al_truthy(xalProperListP(c)) && pairp(tail(c))) ? xalT9cRawLast(tail(c)) : null);
    return xalT9cTvsCase(tail(cls), tvenv, locs, amaps, ctx, ((r === null) ? acc : xalT9cTvsUnion(xalT9cTvsOf(r, tvenv, locs, amaps, ctx), acc)));
  }
}

/** Union of caller TVs across every `match` clause's body result under pattern-tagged binders. */
// local
/** @param {unknown} cls @param {readonly string[]} stags @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {readonly unknown[]} ctx @param {readonly string[]} acc @returns {readonly string[]} */
function xalT9cTvsMatch(cls, stags, tvenv, locs, amaps, ctx, acc) {
  if ((!pairp(cls))) {
    return acc;
  } else {
    const sp = xalSplitMatchClause(head(cls));
    if ((al_at(sp, 0n) === null)) {
      return xalT9cTvsMatch(tail(cls), stags, tvenv, locs, amaps, ctx, acc);
    } else {
      const ntv = xalT9cRawTagPat(al_at(sp, 1n), stags, tvenv);
      const nloc = xalT9cRawPatLocs(al_at(sp, 1n), locs);
      const nam = xalT9cRawPatDropB(al_at(sp, 1n), amaps);
      const r = xalT9cRawLast(al_at(sp, 4n));
      return xalT9cTvsMatch(tail(cls), stags, tvenv, locs, amaps, ctx, ((r === null) ? acc : xalT9cTvsUnion(xalT9cTvsOf(r, ntv, nloc, nam, ctx), acc)));
    }
  }
}

/** Threads caller-TV environment, locals, and `any`-maps through a `let`/`let*`/`par-let` binding list. */
// local
/** @param {unknown} bs @param {boolean} seq @param {ReadonlyMap<string, unknown>} itv @param {ReadonlyMap<string, unknown>} ctv @param {ReadonlyMap<string, boolean>} iloc @param {ReadonlyMap<string, boolean>} cloc @param {ReadonlyMap<string, boolean>} iam @param {ReadonlyMap<string, boolean>} cam @param {readonly unknown[]} ctx @returns {readonly unknown[]} */
function xalT9cTvsBinds(bs, seq, itv, ctv, iloc, cloc, iam, cam, ctx) {
  if ((!pairp(bs))) {
    return [ctv, cloc, cam];
  } else {
    const b = head(bs);
    const ut = (al_truthy(seq) ? ctv : itv);
    const ul = (al_truthy(seq) ? cloc : iloc);
    const ua = (al_truthy(seq) ? cam : iam);
    if ((!(pairp(b) && al_truthy(xalProperListP(b)) && (xalProperListLen(b) === 2n)))) {
      return xalT9cTvsBinds(tail(bs), seq, itv, ctv, iloc, cloc, iam, cam, ctx);
    } else {
      const bv = head(b);
      const nm = xalT9cRawBinderSym(bv);
      const ann = xalT9cRawParamAnn(bv);
      const itvs = xalT9cTvsOf(nth(1n, b), ut, ul, ua, ctx);
      const isAm = al_or(
        ((!(ann === null)) ? xalT9cMapValAnyP(ann) : null),
        () => ((ann === null) ? xalT9cAnyMapP(nth(1n, b), ul, ua) : null)
      );
      const ntv = ((nm === null) ? ctv : ((itvs === null) ? mapDel(ctv, stringDowncase(al_str(nm))) : mapPut(ctv, stringDowncase(al_str(nm)), itvs)));
      const nloc = ((nm === null) ? cloc : mapPut(cloc, stringDowncase(al_str(nm)), true));
      const nam = ((nm === null) ? cam : (al_truthy(isAm) ? mapPut(cam, stringDowncase(al_str(nm)), true) : mapDel(cam, stringDowncase(al_str(nm)))));
      return xalT9cTvsBinds(tail(bs), seq, itv, ntv, iloc, nloc, iam, nam, ctx);
    }
  }
}

/** Binds every variable in `bind`/`mv-let` parameter list `ps` to `tvs` when producer is not a literal `(values ...)`. */
// local
/** @param {unknown} ps @param {readonly string[]} tvs @param {ReadonlyMap<string, unknown>} tvenv @returns {ReadonlyMap<string, unknown>} */
function xalT9cTvsBindAll(ps, tvs, tvenv) {
  if ((!pairp(ps))) {
    return tvenv;
  } else {
    const nm = xalT9cRawBinderSym(head(ps));
    return xalT9cTvsBindAll(tail(ps), tvs, ((nm === null) ? tvenv : ((tvs === null) ? mapDel(tvenv, stringDowncase(al_str(nm))) : mapPut(tvenv, stringDowncase(al_str(nm)), tvs))));
  }
}

/** Binds each variable in `bind`/`mv-let` parameter list `ps` to the caller TVs of its matching `(values ...)` element. */
// local
/** @param {unknown} ps @param {unknown} vs @param {ReadonlyMap<string, unknown>} itv @param {ReadonlyMap<string, unknown>} ctv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {readonly unknown[]} ctx @returns {ReadonlyMap<string, unknown>} */
function xalT9cTvsBindVals(ps, vs, itv, ctv, locs, amaps, ctx) {
  if (((!pairp(ps)) || (!pairp(vs)))) {
    return ctv;
  } else {
    const nm = xalT9cRawBinderSym(head(ps));
    const tvs = xalT9cTvsOf(head(vs), itv, locs, amaps, ctx);
    return xalT9cTvsBindVals(tail(ps), tail(vs), itv, ((nm === null) ? ctv : ((tvs === null) ? mapDel(ctv, stringDowncase(al_str(nm))) : mapPut(ctv, stringDowncase(al_str(nm)), tvs))), locs, amaps, ctx);
  }
}

/** Extracts caller TVs flowing into a constrained generic call's return type from matching arguments. */
// local
/** @param {readonly unknown[]} g @param {unknown} args @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {readonly unknown[]} ctx @returns {readonly string[]} */
function xalT9cTvsGenCall(g, args, tvenv, locs, amaps, ctx) {
  const sig = al_at(g, 5n);
  const rawRt = ((pairp(sig) && al_eq(head(sig), sym("->")) && pairp(tail(sig))) ? head(tail(sig)) : null);
  const tvset = xalT9cTvset(al_at(g, 2n), new Map());
  if ((rawRt === null)) {
    return xalT9cTvsItems(args, tvenv, locs, amaps, ctx, null);
  } else if ((!(al_truthy(xalT9cTyMentionsTvP(rawRt, tvset))))) {
    return null;
  } else {
    return xalT9cTvsItems(args, tvenv, locs, amaps, ctx, null);
  }
}

/**
 * Computes all caller type variables an expression can evaluate to inside a constrained generic body,
 * unioning across `if`/`cond`/`case`/`match`/`and`/`or`/`when`/`let`/`bind` and binder flows.
 */
// local
/** @param {unknown} e @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {readonly unknown[]} ctx @returns {readonly string[]} */
function xalT9cTvsOf(e, tvenv, locs, amaps, ctx) {
  if ((al_len(tvenv) === 0n)) {
    return null;
  } else if ((symbolp(e) && (!(e === null)))) {
    return al_map_get_or(tvenv, stringDowncase(al_str(e)), null);
  } else if ((!pairp(e))) {
    return null;
  } else if ((!(al_truthy(xalProperListP(e)) && symbolp(head(e))))) {
    return xalT9cTvsItems(e, tvenv, locs, amaps, ctx, null);
  } else if (al_truthy(xalT9cAnyMapGetP(e, locs, amaps))) {
    return null;
  } else {
    const hn = stringDowncase(al_str(head(e)));
    if ((al_equal(hn, "quote") || al_equal(hn, "quasiquote") || al_equal(hn, "__xa_vec_lit"))) {
      return null;
    } else if ((al_equal(hn, "if") && (xalProperListLen(e) === 4n))) {
      return xalT9cTvsUnion(xalT9cTvsOf(nth(2n, e), tvenv, locs, amaps, ctx), xalT9cTvsOf(nth(3n, e), tvenv, locs, amaps, ctx));
    } else if ((al_equal(hn, "if") && (xalProperListLen(e) === 3n))) {
      return xalT9cTvsOf(nth(2n, e), tvenv, locs, amaps, ctx);
    } else if (al_equal(hn, "cond")) {
      return xalT9cTvsCond(tail(e), tvenv, locs, amaps, ctx, null);
    } else if ((al_equal(hn, "case") && (xalProperListLen(e) >= 2n))) {
      return xalT9cTvsCase(tail(tail(e)), tvenv, locs, amaps, ctx, null);
    } else if ((al_equal(hn, "match") && (xalProperListLen(e) >= 2n))) {
      return xalT9cTvsMatch(tail(tail(e)), xalT9cTvsOf(head(tail(e)), tvenv, locs, amaps, ctx), tvenv, locs, amaps, ctx, null);
    } else if (((al_equal(hn, "progn") ||
        al_equal(hn, "with-arena") ||
        al_equal(hn, "when") ||
        al_equal(hn, "unless") ||
        al_equal(hn, "and")) &&
      pairp(tail(e)))) {
      return xalT9cTvsOf(xalT9cRawLast(tail(e)), tvenv, locs, amaps, ctx);
    } else if ((al_equal(hn, "or") || al_equal(hn, "values"))) {
      return xalT9cTvsItems(tail(e), tvenv, locs, amaps, ctx, null);
    } else if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) &&
      (xalProperListLen(e) >= 3n) &&
      al_truthy(xalProperListP(head(tail(e)))))) {
      const br = xalT9cTvsBinds(head(tail(e)), al_equal(hn, "let*"), tvenv, tvenv, locs, locs, amaps, amaps, ctx);
      return xalT9cTvsOf(xalT9cRawLast(tail(tail(e))), al_at(br, 0n), al_at(br, 1n), al_at(br, 2n), ctx);
    } else if (((al_equal(hn, "bind") || al_equal(hn, "mv-let")) &&
      (xalProperListLen(e) >= 4n) &&
      al_truthy(xalProperListP(head(tail(e)))))) {
      const ps = head(tail(e));
      const prod = nth(2n, e);
      const vs = (
        (pairp(prod) && al_truthy(xalProperListP(prod)) && al_eq(head(prod), sym("values")))
          ? tail(prod)
          : null
      );
      const base = xalT9cRawDropPs(ps, tvenv);
      const ntv = (
        (vs === null)
          ? xalT9cTvsBindAll(ps, xalT9cTvsOf(prod, tvenv, locs, amaps, ctx), base)
          : xalT9cTvsBindVals(ps, vs, tvenv, base, locs, amaps, ctx)
      );
      return xalT9cTvsOf(xalT9cRawLast(tail(tail(tail(e)))), ntv, xalT9cRawAddLocs(ps, locs), xalT9cRawDropPsB(ps, amaps), ctx);
    } else if ((al_equal(hn, "lambda") &&
      (xalProperListLen(e) >= 3n) &&
      al_truthy(xalProperListP(head(tail(e)))))) {
      const rest = tail(tail(e));
      const hasRt = (pairp(rest) && (al_eq(head(rest), sym("->")) && pairp(tail(rest))));
      const ert = (
        al_truthy(hasRt)
          ? xat9ExpandAnn(head(tail(rest)), al_at(ctx, 9n), xat9Vars(mapKeys(al_at(ctx, 5n)), new Map()))
          : null
      );
      const b = (al_truthy(hasRt) ? tail(tail(rest)) : rest);
      if ((al_truthy(ert) && al_truthy(xalT9cDynamicAnnP(ert)))) {
        return null;
      } else {
        return xalT9cTvsOf(xalT9cRawLast(b), xalT9cRawDropPs(head(tail(e)), tvenv), xalT9cRawAddLocs(head(tail(e)), locs), xalT9cRawDropPsB(head(tail(e)), amaps), ctx);
      }
    } else if (((al_at(ctx, 0n)).has(hn) && (!locs.has(hn)))) {
      const trec = ((al_at(ctx, 1n)).get(((al_at(ctx, 0n)).get(hn) ?? null)) ?? null);
      const tm = xalT9cFindMethod(al_at(trec, 2n), hn);
      const tvs = mapPut(new Map(), stringDowncase(al_str(al_at(trec, 1n))), true);
      if (((!(tm === null)) && (!(al_truthy(xalT9cTyMentionsTvP(al_at(tm, 2n), tvs)))))) {
        return null;
      } else {
        return xalT9cTvsItems(tail(e), tvenv, locs, amaps, ctx, null);
      }
    } else if (((al_at(ctx, 3n)).has(hn) && (!locs.has(hn)))) {
      return xalT9cTvsGenCall(((al_at(ctx, 3n)).get(hn) ?? null), tail(e), tvenv, locs, amaps, ctx);
    } else if (((!locs.has(hn)) && al_truthy(xat9FixedRetP(al_map_get_or(al_at(ctx, 9n), head(e), null))))) {
      return null;
    } else if (((al_at(ctx, 8n)).has(hn) && (!locs.has(hn)))) {
      return null;
    } else if ((al_truthy(xalT9cPolyScalarP(hn)) && (!locs.has(hn)))) {
      return null;
    } else {
      return xalT9cTvsItems(tail(e), tvenv, locs, amaps, ctx, null);
    }
  }
}

/** Checks a list of join-branch expressions `es`, returning `t` if they mix a caller-TV branch with a non-nil concrete branch. */
// local
/** @param {unknown} es @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {readonly unknown[]} ctx @param {boolean} hasTv @param {boolean} hasConc @returns {boolean} */
function xalT9cMixedArmsP(es, tvenv, locs, amaps, ctx, hasTv, hasConc) {
  if ((al_truthy(hasTv) && al_truthy(hasConc))) {
    return true;
  } else if ((!pairp(es))) {
    return null;
  } else {
    const arm = head(es);
    const mx = xalT9cMixedJoinP(arm, tvenv, locs, amaps, ctx);
    if (al_truthy(mx)) {
      return true;
    } else {
      const tvs = xalT9cTvsOf(arm, tvenv, locs, amaps, ctx);
      const nt = (al_truthy(hasTv) ? hasTv : al_bool((!(tvs === null))));
      const nc = (al_truthy(hasConc) ? hasConc : (al_bool((tvs === null)) && al_bool((!(arm === null)))));
      return xalT9cMixedArmsP(tail(es), tvenv, locs, amaps, ctx, nt, nc);
    }
  }
}

/** Extracts result expressions from `cond` clauses for gradual-join detection. */
// local
/** @param {unknown} cls @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalT9cCondResults(cls, acc) {
  if ((!pairp(cls))) {
    return reverse(acc);
  } else {
    const c = head(cls);
    const r = ((pairp(c) && al_truthy(xalProperListP(c))) ? xalT9cRawLast(c) : null);
    return xalT9cCondResults(tail(cls), (pairp(c) ? cons(r, acc) : acc));
  }
}

/** Extracts body result expressions from `case` clauses for gradual-join detection. */
// local
/** @param {unknown} cls @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalT9cCaseResults(cls, acc) {
  if ((!pairp(cls))) {
    return reverse(acc);
  } else {
    const c = head(cls);
    const r = ((pairp(c) && al_truthy(xalProperListP(c)) && pairp(tail(c))) ? xalT9cRawLast(tail(c)) : null);
    return xalT9cCaseResults(tail(cls), ((pairp(c) && pairp(tail(c))) ? cons(r, acc) : acc));
  }
}

/** Detects a gradual match join using each arm's own lexical scope. */
// local
/** @param {unknown} cls @param {readonly string[]} stags @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {readonly unknown[]} ctx @param {boolean} hasTv @param {boolean} hasConc @returns {boolean} */
function xalT9cMixedMatchP(cls, stags, tvenv, locs, amaps, ctx, hasTv, hasConc) {
  if ((al_truthy(hasTv) && al_truthy(hasConc))) {
    return true;
  } else if ((!pairp(cls))) {
    return null;
  } else {
    const sp = xalSplitMatchClause(head(cls));
    if ((al_at(sp, 0n) === null)) {
      return xalT9cMixedMatchP(tail(cls), stags, tvenv, locs, amaps, ctx, hasTv, hasConc);
    } else {
      const ntv = xalT9cRawTagPat(al_at(sp, 1n), stags, tvenv);
      const nloc = xalT9cRawPatLocs(al_at(sp, 1n), locs);
      const nam = xalT9cRawPatDropB(al_at(sp, 1n), amaps);
      const r = xalT9cRawLast(al_at(sp, 4n));
      const tagged = al_bool((!(xalT9cTvsOf(r, ntv, nloc, nam, ctx) === null)));
      return al_or(
        xalT9cMixedJoinP(r, ntv, nloc, nam, ctx),
        () => xalT9cMixedMatchP(tail(cls), stags, tvenv, locs, amaps, ctx, (al_truthy(hasTv) ? hasTv : tagged), (al_truthy(hasConc) ? hasConc : al_bool((!al_truthy(tagged)))))
      );
    }
  }
}

/** True when a `cond` clause list includes a `t`, `else`, or `otherwise` catch-all arm. */
// local
/** @param {unknown} cls @returns {boolean} */
function xalT9cCondHasDefP(cls) {
  if ((!pairp(cls))) {
    return null;
  } else {
    const c = head(cls);
    if ((pairp(c) &&
      symbolp(head(c)) &&
      (al_eq(head(c), true) || al_eq(head(c), sym("else")) || al_eq(head(c), sym("otherwise"))))) {
      return true;
    } else {
      return xalT9cCondHasDefP(tail(cls));
    }
  }
}

/** True when a `case` clause list includes an `else` or `t` default arm with a body. */
// local
/** @param {unknown} cls @returns {boolean} */
function xalT9cCaseHasDefP(cls) {
  if ((!pairp(cls))) {
    return null;
  } else {
    const c = head(cls);
    if ((pairp(c) &&
      pairp(tail(c)) &&
      symbolp(head(c)) &&
      (al_eq(head(c), sym("else")) || al_eq(head(c), true)))) {
      return true;
    } else {
      return xalT9cCaseHasDefP(tail(cls));
    }
  }
}

/** True when expanded parameter annotation `epty` is a function type or nullable function type. */
// local
/** @param {unknown} epty @returns {boolean} */
function xalT9cFnSlotP(epty) {
  return al_or(
    xat9FnTypeP(epty),
    () => (
      pairp(epty)
        ? (
          al_eq(head(epty), sym("?"))
            ? (pairp(tail(epty)) ? xat9FnTypeP(head(tail(epty))) : null)
            : null
        )
        : null
    )
  );
}

/** True when `arg` is a gradual join that the compiler accepts at `epty` (never a tail-lambda join at a fn slot). */
// local
/** @param {unknown} epty @param {unknown} arg @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {readonly unknown[]} ctx @returns {boolean} */
function xalT9cArgMixedOkP(epty, arg, tvenv, locs, amaps, ctx) {
  return (
    al_truthy(xalT9cMixedJoinP(arg, tvenv, locs, amaps, ctx))
      ? al_bool((!(al_truthy(xalT9cFnSlotP(epty)) && al_truthy(xat9TailLambdaP(arg)))))
      : null
  );
}

/** True when `xat9-type` infers a definite, caller-TV-free type for `e` under `xenv`. */
// local
/** @param {unknown} e @param {ReadonlyMap<string, unknown>} xenv @param {readonly unknown[]} xctx @returns {boolean} */
function xalT9cGradualP(e, xenv, xctx) {
  return xat9GradualFreeP(e, xenv, al_at(xctx, 1n), al_at(xctx, 0n));
}

/**
 * True when `arg` is a gradual-join form (`if`, `cond`, `case`, `or`, nested `if`, or wrapper) mixing a caller-TV
 * branch with a non-nil concrete branch, so the compiler infers `any` at a plain callee parameter.
 */
// local
/** @param {unknown} arg @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {readonly unknown[]} ctx @returns {boolean} */
function xalT9cMixedJoinP(arg, tvenv, locs, amaps, ctx) {
  if ((!(pairp(arg) && al_truthy(xalProperListP(arg)) && symbolp(head(arg)) && (!(head(arg) === null))))) {
    return null;
  } else {
    const hn = stringDowncase(al_str(head(arg)));
    const n = xalProperListLen(arg);
    if ((al_equal(hn, "if") && (n === 4n))) {
      const a = nth(2n, arg);
      const b = nth(3n, arg);
      if (((a === null) || (b === null))) {
        return al_bool((!(xalT9cTvsOf((al_truthy(a) ? a : b), tvenv, locs, amaps, ctx) === null)));
      } else {
        return xalT9cMixedArmsP([a, b], tvenv, locs, amaps, ctx, null, null);
      }
    } else if (al_equal(hn, "cond")) {
      return (
        (!al_truthy(xalT9cCondHasDefP(tail(arg))))
          ? true
          : xalT9cMixedArmsP(xalT9cCondResults(tail(arg), null), tvenv, locs, amaps, ctx, null, null)
      );
    } else if ((al_equal(hn, "case") && (n >= 2n))) {
      return (
        (!al_truthy(xalT9cCaseHasDefP(tail(tail(arg)))))
          ? true
          : xalT9cMixedArmsP(xalT9cCaseResults(tail(tail(arg)), null), tvenv, locs, amaps, ctx, null, null)
      );
    } else if ((al_equal(hn, "match") && (n >= 2n))) {
      return xalT9cMixedMatchP(tail(tail(arg)), xalT9cTvsOf(head(tail(arg)), tvenv, locs, amaps, ctx), tvenv, locs, amaps, ctx, null, null);
    } else if (al_equal(hn, "or")) {
      return xalT9cMixedArmsP(tail(arg), tvenv, locs, amaps, ctx, null, null);
    } else if (((al_equal(hn, "progn") || al_equal(hn, "with-arena")) && pairp(tail(arg)))) {
      return xalT9cMixedJoinP(xalT9cRawLast(tail(arg)), tvenv, locs, amaps, ctx);
    } else if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) &&
      (n >= 3n) &&
      al_truthy(xalProperListP(head(tail(arg)))))) {
      const br = xalT9cTvsBinds(head(tail(arg)), al_equal(hn, "let*"), tvenv, tvenv, locs, locs, amaps, amaps, ctx);
      return xalT9cMixedJoinP(xalT9cRawLast(tail(tail(arg))), al_at(br, 0n), al_at(br, 1n), al_at(br, 2n), ctx);
    } else {
      return null;
    }
  }
}

/** Checks arguments of a plain def / struct / data / direct lambda call against concrete parameter annotations. */
// local
/** @param {string} hn @param {readonly unknown[]} ps @param {unknown} args @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {ReadonlyMap<string, unknown>} xenv @param {readonly unknown[]} xctx @param {readonly unknown[]} ctx @returns {[boolean, unknown]} */
function xalT9cRawCheckPargs(hn, ps, args, tvenv, locs, amaps, xenv, xctx, ctx) {
  if (((!pairp(ps)) || (!pairp(args)))) {
    return cons(true, true);
  } else {
    const ann = xat9ExpandAnn(tail(head(ps)), al_at(ctx, 9n), new Map());
    if (al_eq(ann, sym("__xat9_budget_err"))) {
      return cons(null, "Type alias expansion size limit exceeded");
    } else if (((!(ann === null)) &&
      (!al_truthy(xalT9cDynamicAnnP(ann))) &&
      (!(xalT9cTvsOf(head(args), tvenv, locs, amaps, ctx) === null)) &&
      (!(al_truthy(xat9SlotOkP(ann, head(args), xenv, al_at(xctx, 0n))) &&
        (!(al_truthy(xalT9cFnSlotP(ann)) && al_truthy(xat9TailLambdaP(head(args))))))) &&
      (!(al_truthy(xalT9cArgMixedOkP(ann, head(args), tvenv, locs, amaps, ctx)))))) {
      return cons(
        null,
        ("Trait error: an argument to " + hn + " of a caller type variable does not have its declared type inside a constrained generic")
      );
    } else {
      return xalT9cRawCheckPargs(hn, tail(ps), tail(args), tvenv, locs, amaps, xenv, xctx, ctx);
    }
  }
}

/** Checks typed binders of `bind` / `mv-let` against their producer components, refusing concrete relabeling. */
// local
/** @param {unknown} ps @param {unknown} vs @param {unknown} prod @param {readonly string[]} ptvs @param {ReadonlyMap<string, unknown>} tvmap @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {ReadonlyMap<string, unknown>} xenv @param {readonly unknown[]} xctx @param {readonly unknown[]} ctx @returns {[boolean, unknown]} */
function xalT9cRawCheckBindPs(ps, vs, prod, ptvs, tvmap, tvenv, locs, amaps, xenv, xctx, ctx) {
  if ((!pairp(ps))) {
    return cons(true, true);
  } else {
    const p = head(ps);
    const ann = xat9ExpandAnn(xalT9cRawParamAnn(p), al_at(ctx, 9n), al_at(xctx, 1n));
    const vexpr = (pairp(vs) ? head(vs) : prod);
    const itvs = ((vs === null) ? ptvs : (pairp(vs) ? xalT9cTvsOf(head(vs), tvenv, locs, amaps, ctx) : null));
    if (al_eq(ann, sym("__xat9_budget_err"))) {
      return cons(null, "Type alias expansion size limit exceeded");
    } else if (((!(ann === null)) &&
      (!al_truthy(xalT9cDynamicAnnP(ann))) &&
      (!(al_truthy(xalT9cStrSubsetP(itvs, xalT9cAnnTvs(ann, tvmap, null))))) &&
      (!(al_truthy(xat9SlotOkP(ann, vexpr, xenv, al_at(xctx, 0n))) &&
        (!(al_truthy(xalT9cFnSlotP(ann)) && al_truthy(xat9TailLambdaP(vexpr)))))))) {
      return cons(
        null,
        "Trait error: typed bind declares another type than its value of a caller type variable inside a constrained generic"
      );
    } else {
      return xalT9cRawCheckBindPs(tail(ps), (pairp(vs) ? tail(vs) : null), prod, ptvs, tvmap, tvenv, locs, amaps, xenv, xctx, ctx);
    }
  }
}

/** Builds `(nil . ann)` parameter list from a lambda's parameter list for direct-call argument checking. */
// local
/** @param {unknown} ps @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalT9cLamPsig(ps, acc) {
  if ((!pairp(ps))) {
    return reverse(acc);
  } else {
    return xalT9cLamPsig(tail(ps), cons(cons(null, xalT9cRawParamAnn(head(ps))), acc));
  }
}

/** Walks raw `let`/`let*`/`par-let` bindings checking initializers and typed relabeling against caller TVs. */
// local
/** @param {unknown} bs @param {boolean} seq @param {ReadonlyMap<string, unknown>} itv @param {ReadonlyMap<string, unknown>} ctv @param {ReadonlyMap<string, boolean>} iloc @param {ReadonlyMap<string, boolean>} cloc @param {ReadonlyMap<string, boolean>} iam @param {ReadonlyMap<string, boolean>} cam @param {ReadonlyMap<string, unknown>} ix @param {ReadonlyMap<string, unknown>} cx @param {readonly unknown[]} xctx @param {ReadonlyMap<string, unknown>} tvmap @param {readonly unknown[]} ctx @returns {[boolean, unknown]} */
function xalT9cRawCheckBinds(bs, seq, itv, ctv, iloc, cloc, iam, cam, ix, cx, xctx, tvmap, ctx) {
  if ((!pairp(bs))) {
    return cons(true, [ctv, cloc, cam, cx]);
  } else {
    const b = head(bs);
    const ut = (al_truthy(seq) ? ctv : itv);
    const ul = (al_truthy(seq) ? cloc : iloc);
    const ua = (al_truthy(seq) ? cam : iam);
    const ux = (al_truthy(seq) ? cx : ix);
    if ((!(pairp(b) && al_truthy(xalProperListP(b)) && (xalProperListLen(b) === 2n)))) {
      return xalT9cRawCheckBinds(tail(bs), seq, itv, ctv, iloc, cloc, iam, cam, ix, cx, xctx, tvmap, ctx);
    } else {
      const ir = xalT9cRawCheckExpr(nth(1n, b), ut, ul, ua, ux, xctx, tvmap, ctx);
      if ((head(ir) === null)) {
        return ir;
      } else {
        const bv = head(b);
        const ann = xat9ExpandAnn(xalT9cRawParamAnn(bv), al_at(ctx, 9n), al_at(xctx, 1n));
        const nm = xalT9cRawBinderSym(bv);
        const itvs = xalT9cTvsOf(nth(1n, b), ut, ul, ua, ctx);
        const isAm = al_or(
          ((!(ann === null)) ? xalT9cMapValAnyP(ann) : null),
          () => ((ann === null) ? xalT9cAnyMapP(nth(1n, b), ul, ua) : null)
        );
        if (al_eq(ann, sym("__xat9_budget_err"))) {
          return cons(null, "Type alias expansion size limit exceeded");
        } else if (((!(ann === null)) &&
          (!al_truthy(xalT9cDynamicAnnP(ann))) &&
          (!(al_truthy(xalT9cStrSubsetP(itvs, xalT9cAnnTvs(ann, tvmap, null))))) &&
          (!(al_truthy(xat9SlotOkP(ann, nth(1n, b), ux, al_at(xctx, 0n))) &&
            (!(al_truthy(xalT9cFnSlotP(ann)) && al_truthy(xat9TailLambdaP(nth(1n, b))))))))) {
          return cons(
            null,
            "Trait error: typed binding declares another type than its value of a caller type variable inside a constrained generic"
          );
        } else {
          const rty = xat9Type(nth(1n, b), ux, al_at(xctx, 0n));
          if (al_truthy(xat9BudgetErrMsg(rty))) {
            return cons(null, xat9BudgetErrMsg(rty));
          } else {
            const ntv = ((nm === null) ? ctv : ((itvs === null) ? mapDel(ctv, stringDowncase(al_str(nm))) : mapPut(ctv, stringDowncase(al_str(nm)), itvs)));
            const nloc = ((nm === null) ? cloc : mapPut(cloc, stringDowncase(al_str(nm)), true));
            const nam = ((nm === null) ? cam : (al_truthy(isAm) ? mapPut(cam, stringDowncase(al_str(nm)), true) : mapDel(cam, stringDowncase(al_str(nm)))));
            const nx = xat9LetBindOne(bv, rty, cx, al_at(xctx, 0n), al_at(xctx, 1n));
            return xalT9cRawCheckBinds(tail(bs), seq, itv, ntv, iloc, nloc, iam, nam, ix, nx, xctx, tvmap, ctx);
          }
        }
      }
    }
  }
}

/** Walks a list of raw expressions inside a constrained generic body. */
// local
/** @param {unknown} es @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {ReadonlyMap<string, unknown>} xenv @param {readonly unknown[]} xctx @param {ReadonlyMap<string, unknown>} tvmap @param {readonly unknown[]} ctx @returns {[boolean, unknown]} */
function xalT9cRawCheckItems(es, tvenv, locs, amaps, xenv, xctx, tvmap, ctx) {
  if ((!pairp(es))) {
    return cons(true, true);
  } else {
    const r = xalT9cRawCheckExpr(head(es), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
    if ((head(r) === null)) {
      return r;
    } else {
      return xalT9cRawCheckItems(tail(es), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
    }
  }
}

/** Rejects any operand carrying a caller type variable at an operand-typed builtin unless gradual. */
// local
/** @param {string} hn @param {unknown} args @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {ReadonlyMap<string, unknown>} xenv @param {readonly unknown[]} xctx @param {readonly unknown[]} ctx @returns {[boolean, unknown]} */
function xalT9cRawCheckOpArgs(hn, args, tvenv, locs, amaps, xenv, xctx, ctx) {
  if ((!pairp(args))) {
    return cons(true, true);
  } else if (((!(xalT9cTvsOf(head(args), tvenv, locs, amaps, ctx) === null)) &&
    (!(al_truthy(xalT9cGradualP(head(args), xenv, xctx)))))) {
    return cons(
      null,
      ("Trait error: " + hn + " takes a value of a caller type variable inside a constrained generic")
    );
  } else {
    return xalT9cRawCheckOpArgs(hn, tail(args), tvenv, locs, amaps, xenv, xctx, ctx);
  }
}

/** Walks raw `match` clauses tagging pattern variables with scrutinee caller TVs. */
// local
/** @param {unknown} cls @param {readonly string[]} stags @param {unknown} sty @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {ReadonlyMap<string, unknown>} xenv @param {readonly unknown[]} xctx @param {ReadonlyMap<string, unknown>} tvmap @param {readonly unknown[]} ctx @returns {[boolean, unknown]} */
function xalT9cRawCheckMatch(cls, stags, sty, tvenv, locs, amaps, xenv, xctx, tvmap, ctx) {
  if ((!pairp(cls))) {
    return cons(true, true);
  } else {
    const sp = xalSplitMatchClause(head(cls));
    if ((al_at(sp, 0n) === null)) {
      return xalT9cRawCheckMatch(tail(cls), stags, sty, tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
    } else {
      const ntv = xalT9cRawTagPat(al_at(sp, 1n), stags, tvenv);
      const nloc = xalT9cRawPatLocs(al_at(sp, 1n), locs);
      const nam = xalT9cRawPatDropB(al_at(sp, 1n), amaps);
      const nx = xat9PatternTypes(al_at(sp, 1n), sty, xenv, al_at(xctx, 0n));
      const gr = (
        al_truthy(al_at(sp, 2n))
          ? xalT9cRawCheckExpr(al_at(sp, 3n), ntv, nloc, nam, nx, xctx, tvmap, ctx)
          : cons(true, true)
      );
      if ((head(gr) === null)) {
        return gr;
      } else {
        const br = xalT9cRawCheckItems(al_at(sp, 4n), ntv, nloc, nam, nx, xctx, tvmap, ctx);
        if ((head(br) === null)) {
          return br;
        } else {
          return xalT9cRawCheckMatch(tail(cls), stags, sty, tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
        }
      }
    }
  }
}

/** Walks raw `case` clauses skipping datum key lists. */
// local
/** @param {unknown} cls @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {ReadonlyMap<string, unknown>} xenv @param {readonly unknown[]} xctx @param {ReadonlyMap<string, unknown>} tvmap @param {readonly unknown[]} ctx @returns {[boolean, unknown]} */
function xalT9cRawCheckCase(cls, tvenv, locs, amaps, xenv, xctx, tvmap, ctx) {
  if ((!pairp(cls))) {
    return cons(true, true);
  } else {
    const c = head(cls);
    if ((!(pairp(c) && al_truthy(xalProperListP(c)) && pairp(tail(c))))) {
      return xalT9cRawCheckCase(tail(cls), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
    } else {
      const r = xalT9cRawCheckItems(tail(c), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
      if ((head(r) === null)) {
        return r;
      } else {
        return xalT9cRawCheckCase(tail(cls), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
      }
    }
  }
}

/** Walks raw `cond` clauses checking all test and body forms while threading flow narrowing into `xenv`. */
// local
/** @param {unknown} cls @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {ReadonlyMap<string, unknown>} xenv @param {readonly unknown[]} xctx @param {ReadonlyMap<string, unknown>} tvmap @param {readonly unknown[]} ctx @returns {[boolean, unknown]} */
function xalT9cRawCheckCond(cls, tvenv, locs, amaps, xenv, xctx, tvmap, ctx) {
  if ((!pairp(cls))) {
    return cons(true, true);
  } else {
    const c = head(cls);
    if ((!(pairp(c) && al_truthy(xalProperListP(c))))) {
      return xalT9cRawCheckCond(tail(cls), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
    } else {
      const tr = xalT9cRawCheckExpr(head(c), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
      if ((head(tr) === null)) {
        return tr;
      } else {
        const br = xalT9cRawCheckItems(tail(c), tvenv, locs, amaps, xat9Narrow(head(c), true, xenv, al_at(xctx, 0n)), xctx, tvmap, ctx);
        if ((head(br) === null)) {
          return br;
        } else {
          return xalT9cRawCheckCond(tail(cls), tvenv, locs, amaps, xat9Narrow(head(c), null, xenv, al_at(xctx, 0n)), xctx, tvmap, ctx);
        }
      }
    }
  }
}

/** Builds `(nil . ann)` parameter list for a constrained generic, keeping only concrete (non-callee-TV) annotations. */
// local
/** @param {unknown} ps @param {ReadonlyMap<string, unknown>} tvset @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalT9cGenConcPsig(ps, tvset, acc) {
  if ((!pairp(ps))) {
    return reverse(acc);
  } else {
    const ann = xalT9cRawParamAnn(head(ps));
    const keep = (((!(ann === null)) && (!(al_truthy(xalT9cTyMentionsTvP(ann, tvset))))) ? ann : null);
    return xalT9cGenConcPsig(tail(ps), tvset, cons(cons(null, keep), acc));
  }
}

/** Checks a non-symbol-headed call, validating direct `((lambda ps ...) args...)` parameter types. */
// local
/** @param {unknown} e @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {ReadonlyMap<string, unknown>} xenv @param {readonly unknown[]} xctx @param {ReadonlyMap<string, unknown>} tvmap @param {readonly unknown[]} ctx @returns {[boolean, unknown]} */
function xalT9cRawCheckNonSym(e, tvenv, locs, amaps, xenv, xctx, tvmap, ctx) {
  const hd = head(e);
  const isLam = (
    pairp(hd)
      ? (
        al_truthy(xalProperListP(hd))
          ? (
            (xalProperListLen(hd) >= 3n)
              ? (al_eq(head(hd), sym("lambda")) ? xalProperListP(head(tail(hd))) : null)
              : null
          )
          : null
      )
      : null
  );
  const lr = (
    al_truthy(isLam)
      ? xalT9cRawCheckPargs("lambda", xalT9cLamPsig(head(tail(hd)), null), tail(e), tvenv, locs, amaps, xenv, xctx, ctx)
      : cons(true, true)
  );
  if ((head(lr) === null)) {
    return lr;
  } else {
    return xalT9cRawCheckItems(e, tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
  }
}

/** Pre-substitution caller-TV flow check over one raw expression inside a constrained generic body. */
// local
/** @param {unknown} e @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {ReadonlyMap<string, unknown>} xenv @param {readonly unknown[]} xctx @param {ReadonlyMap<string, unknown>} tvmap @param {readonly unknown[]} ctx @returns {[boolean, unknown]} */
function xalT9cRawCheckExpr(e, tvenv, locs, amaps, xenv, xctx, tvmap, ctx) {
  if ((!pairp(e))) {
    return cons(true, true);
  } else if ((!al_truthy(xalProperListP(e)))) {
    return cons(true, true);
  } else if ((!symbolp(head(e)))) {
    return xalT9cRawCheckNonSym(e, tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
  } else {
    const hn = stringDowncase(al_str(head(e)));
    if ((al_equal(hn, "quote") || al_equal(hn, "quasiquote") || al_equal(hn, "__xa_vec_lit"))) {
      return cons(true, true);
    } else if ((al_equal(hn, "if") && (xalProperListLen(e) >= 3n))) {
      const cr = xalT9cRawCheckExpr(head(tail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
      if ((head(cr) === null)) {
        return cr;
      } else {
        const tr = xalT9cRawCheckExpr(nth(2n, e), tvenv, locs, amaps, xat9Narrow(head(tail(e)), true, xenv, al_at(xctx, 0n)), xctx, tvmap, ctx);
        if (((head(tr) === null) || (xalProperListLen(e) < 4n))) {
          return tr;
        } else {
          return xalT9cRawCheckExpr(nth(3n, e), tvenv, locs, amaps, xat9Narrow(head(tail(e)), null, xenv, al_at(xctx, 0n)), xctx, tvmap, ctx);
        }
      }
    } else if (((al_equal(hn, "when") || al_equal(hn, "unless")) && (xalProperListLen(e) >= 2n))) {
      const cr = xalT9cRawCheckExpr(head(tail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
      if ((head(cr) === null)) {
        return cr;
      } else {
        return xalT9cRawCheckItems(tail(tail(e)), tvenv, locs, amaps, xat9Narrow(head(tail(e)), al_equal(hn, "when"), xenv, al_at(xctx, 0n)), xctx, tvmap, ctx);
      }
    } else if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) &&
      (xalProperListLen(e) >= 3n) &&
      al_truthy(xalProperListP(head(tail(e)))))) {
      const br = xalT9cRawCheckBinds(head(tail(e)), al_equal(hn, "let*"), tvenv, tvenv, locs, locs, amaps, amaps, xenv, xenv, xctx, tvmap, ctx);
      if ((head(br) === null)) {
        return br;
      } else {
        return xalT9cRawCheckItems(tail(tail(e)), al_at(tail(br), 0n), al_at(tail(br), 1n), al_at(tail(br), 2n), al_at(tail(br), 3n), xctx, tvmap, ctx);
      }
    } else if (((al_equal(hn, "bind") || al_equal(hn, "mv-let")) &&
      (xalProperListLen(e) >= 4n) &&
      al_truthy(xalProperListP(head(tail(e)))))) {
      const ps = head(tail(e));
      const prod = nth(2n, e);
      const vs = (
        (pairp(prod) && al_truthy(xalProperListP(prod)) && al_eq(head(prod), sym("values")))
          ? tail(prod)
          : null
      );
      const ptvs = xalT9cTvsOf(prod, tvenv, locs, amaps, ctx);
      const base = xalT9cRawDropPs(ps, tvenv);
      const ntv = (
        (vs === null)
          ? xalT9cTvsBindAll(ps, ptvs, base)
          : xalT9cTvsBindVals(ps, vs, tvenv, base, locs, amaps, ctx)
      );
      const nloc = xalT9cRawAddLocs(ps, locs);
      const nam = xalT9cRawDropPsB(ps, amaps);
      const vts = xat9ValuesTypes(prod, xenv, al_at(xctx, 0n));
      const pr = (
        al_truthy(xat9BudgetErrMsg(vts))
          ? cons(null, xat9BudgetErrMsg(vts))
          : xalT9cRawCheckExpr(prod, tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
      );
      if ((head(pr) === null)) {
        return pr;
      } else {
        const cr = xalT9cRawCheckBindPs(ps, vs, prod, ptvs, tvmap, tvenv, locs, amaps, xenv, xctx, ctx);
        if ((head(cr) === null)) {
          return cr;
        } else {
          return xalT9cRawCheckItems(tail(tail(tail(e))), ntv, nloc, nam, xat9BindTypes(ps, vts, xenv, al_at(xctx, 0n), al_at(xctx, 1n)), xctx, tvmap, ctx);
        }
      }
    } else if ((al_equal(hn, "lambda") &&
      (xalProperListLen(e) >= 3n) &&
      al_truthy(xalProperListP(head(tail(e)))))) {
      const rest = tail(tail(e));
      const b = ((pairp(rest) && al_eq(head(rest), sym("->")) && pairp(tail(rest))) ? tail(tail(rest)) : rest);
      return xalT9cRawCheckItems(b, xalT9cRawDropPs(head(tail(e)), tvenv), xalT9cRawAddLocs(head(tail(e)), locs), xalT9cRawDropPsB(head(tail(e)), amaps), xat9BindTypes(head(tail(e)), null, xenv, al_at(xctx, 0n), al_at(xctx, 1n)), xctx, tvmap, ctx);
    } else if ((al_equal(hn, "match") && (xalProperListLen(e) >= 2n))) {
      const sr = xalT9cRawCheckExpr(head(tail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
      if ((head(sr) === null)) {
        return sr;
      } else {
        const sty = xat9Type(head(tail(e)), xenv, al_at(xctx, 0n));
        if (al_truthy(xat9BudgetErrMsg(sty))) {
          return cons(null, xat9BudgetErrMsg(sty));
        } else {
          return xalT9cRawCheckMatch(tail(tail(e)), xalT9cTvsOf(head(tail(e)), tvenv, locs, amaps, ctx), sty, tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
        }
      }
    } else if ((al_equal(hn, "case") && (xalProperListLen(e) >= 2n))) {
      const sr = xalT9cRawCheckExpr(head(tail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
      if ((head(sr) === null)) {
        return sr;
      } else {
        return xalT9cRawCheckCase(tail(tail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
      }
    } else if (al_equal(hn, "cond")) {
      return xalT9cRawCheckCond(tail(e), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
    } else {
      const pr = (locs.has(hn) ? cons(true, true) : ((al_at(ctx, 8n)).has(hn) ? xalT9cRawCheckPargs(hn, ((al_at(ctx, 8n)).get(hn) ?? null), tail(e), tvenv, locs, amaps, xenv, xctx, ctx) : ((al_at(ctx, 3n)).has(hn) ? (() => {
        const g = ((al_at(ctx, 3n)).get(hn) ?? null);
        return xalT9cRawCheckPargs(hn, xalT9cGenConcPsig(al_at(g, 4n), xalT9cTvset(al_at(g, 2n), new Map()), null), tail(e), tvenv, locs, amaps, xenv, xctx, ctx);
      })() : (al_truthy(xalT9cOperandOpP(hn)) ? xalT9cRawCheckOpArgs(hn, tail(e), tvenv, locs, amaps, xenv, xctx, ctx) : cons(true, true)))));
      if ((head(pr) === null)) {
        return pr;
      } else {
        return xalT9cRawCheckItems(tail(e), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
      }
    }
  }
}

/** Classifies a TV-mentioning return type as `'bare`, `'opt`, `'list`, `'vec`, or nil if concrete arms are permitted. */
// local
/** @param {unknown} rawRet @param {ReadonlyMap<string, unknown>} tvmap @returns {unknown} */
function xalT9cRetTvKind(rawRet, tvmap) {
  if ((symbolp(rawRet) && (!(rawRet === null)) && tvmap.has(stringDowncase(al_str(rawRet))))) {
    return sym("bare");
  } else if ((!(pairp(rawRet) &&
    al_truthy(xalProperListP(rawRet)) &&
    symbolp(head(rawRet)) &&
    (!(head(rawRet) === null))))) {
    return null;
  } else {
    const h = stringDowncase(al_str(head(rawRet)));
    const n = xalProperListLen(rawRet);
    if (((n === 2n) && al_equal(h, "?"))) {
      if ((!(xalT9cRetTvKind(nth(1n, rawRet), tvmap) === null))) {
        return sym("opt");
      } else {
        return null;
      }
    } else if (((n === 2n) && al_equal(h, "list"))) {
      if ((!(xalT9cRetTvKind(nth(1n, rawRet), tvmap) === null))) {
        return sym("list");
      } else {
        return null;
      }
    } else if ((((n === 2n) || (n === 3n)) && (al_equal(h, "vec") || al_equal(h, "pvec")))) {
      if ((!(xalT9cRetTvKind(nth(1n, rawRet), tvmap) === null))) {
        return sym("vec");
      } else {
        return null;
      }
    } else if (((n === 3n) && al_equal(h, "pair"))) {
      if (((!(xalT9cRetTvKind(nth(1n, rawRet), tvmap) === null)) ||
        (!(xalT9cRetTvKind(nth(2n, rawRet), tvmap) === null)))) {
        return sym("bare");
      } else {
        return null;
      }
    } else if (((n === 2n) && pairp(nth(1n, rawRet)))) {
      return xalT9cRetTvKind(head(rawRet), tvmap);
    } else {
      return null;
    }
  }
}

/** True for builtins that always return a concrete scalar type (i64/bool/str), never `any` or a caller TV. */
// local
/** @param {string} hn @returns {boolean} */
function xalT9cConcBuiltinP(hn) {
  return al_or(
    xalT9cPolyScalarP(hn),
    () => al_or(
      xalT9cOperandOpP(hn),
      () => (al_equal(hn, "/") || (al_equal(hn, "mod") || (al_equal(hn, "=") || al_equal(hn, "char-code"))))
    )
  );
}

/** True when expression `e` (with no caller TVs) definitely has a concrete non-`any` static type. */
// local
/** @param {unknown} e @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} cenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {readonly unknown[]} ctx @returns {boolean} */
function xalT9cExprConcreteP(e, tvenv, cenv, locs, amaps, ctx) {
  if ((e === null)) {
    return null;
  } else if ((numberp(e) || stringp(e) || al_eq(e, true))) {
    return true;
  } else if (symbolp(e)) {
    return al_map_get_or(cenv, stringDowncase(al_str(e)), null);
  } else if ((!(pairp(e) && al_truthy(xalProperListP(e)) && symbolp(head(e)) && (!(head(e) === null))))) {
    return null;
  } else {
    const hn = stringDowncase(al_str(head(e)));
    if ((al_equal(hn, "quote") || al_equal(hn, "quasiquote") || al_equal(hn, "__xa_vec_lit"))) {
      return true;
    } else if ((al_equal(hn, "list") || al_equal(hn, "vec"))) {
      return pairp(tail(e));
    } else if ((al_equal(hn, "cons") ||
      al_equal(hn, "tuple") ||
      al_equal(hn, "map") ||
      al_equal(hn, "make-map"))) {
      return true;
    } else if (((al_equal(hn, "car") || al_equal(hn, "cdr") || al_equal(hn, "at") || al_equal(hn, "vec-ref")) &&
      pairp(tail(e)))) {
      return xalT9cExprConcreteP(head(tail(e)), tvenv, cenv, locs, amaps, ctx);
    } else if ((al_equal(hn, "nth") && pairp(tail(e)) && pairp(tail(tail(e))))) {
      return xalT9cExprConcreteP(nth(2n, e), tvenv, cenv, locs, amaps, ctx);
    } else if (((al_equal(hn, "progn") || al_equal(hn, "with-arena")) && pairp(tail(e)))) {
      return xalT9cExprConcreteP(xalT9cRawLast(tail(e)), tvenv, cenv, locs, amaps, ctx);
    } else if (locs.has(hn)) {
      return null;
    } else if (al_truthy(xalT9cConcBuiltinP(hn))) {
      return true;
    } else if ((al_at(ctx, 0n)).has(hn)) {
      const trec = ((al_at(ctx, 1n)).get(((al_at(ctx, 0n)).get(hn) ?? null)) ?? null);
      const tm = xalT9cFindMethod(al_at(trec, 2n), hn);
      const tvs = mapPut(new Map(), stringDowncase(al_str(al_at(trec, 1n))), true);
      return (
        al_bool((!(tm === null))) &&
        (
          al_bool((!(al_truthy(xalT9cDynamicAnnP(al_at(tm, 2n)))))) &&
          al_bool((!(al_truthy(xalT9cTyMentionsTvP(al_at(tm, 2n), tvs)))))
        )
      );
    } else if ((al_at(ctx, 3n)).has(hn)) {
      const g = ((al_at(ctx, 3n)).get(hn) ?? null);
      const sig = al_at(g, 5n);
      const rt = ((pairp(sig) && al_eq(head(sig), sym("->")) && pairp(tail(sig))) ? head(tail(sig)) : null);
      const tvset = xalT9cTvset(al_at(g, 2n), new Map());
      return (
        al_bool((!(rt === null))) &&
        (
          al_bool((!al_truthy(xalT9cDynamicAnnP(rt)))) &&
          al_bool((!(al_truthy(xalT9cTyMentionsTvP(rt, tvset)))))
        )
      );
    } else if ((al_at(ctx, 4n)).has(hn)) {
      return al_bool((!(((al_at(ctx, 4n)).get(hn) ?? null) === null)));
    } else {
      return null;
    }
  }
}

/** Threads `tvenv`, `cenv`, `locs`, and `amaps` through `let`/`let*`/`par-let` bindings for return-position checks. */
// local
/** @param {unknown} bs @param {boolean} seq @param {ReadonlyMap<string, unknown>} itv @param {ReadonlyMap<string, unknown>} ctv @param {ReadonlyMap<string, boolean>} ic @param {ReadonlyMap<string, boolean>} cc @param {ReadonlyMap<string, boolean>} iloc @param {ReadonlyMap<string, boolean>} cloc @param {ReadonlyMap<string, boolean>} iam @param {ReadonlyMap<string, boolean>} cam @param {ReadonlyMap<string, unknown>} tvmap @param {readonly unknown[]} ctx @returns {readonly unknown[]} */
function xalT9cRetBinds(bs, seq, itv, ctv, ic, cc, iloc, cloc, iam, cam, tvmap, ctx) {
  if ((!pairp(bs))) {
    return [ctv, cc, cloc, cam];
  } else {
    const b = head(bs);
    const ut = (al_truthy(seq) ? ctv : itv);
    const uc = (al_truthy(seq) ? cc : ic);
    const ul = (al_truthy(seq) ? cloc : iloc);
    const ua = (al_truthy(seq) ? cam : iam);
    if ((!(pairp(b) && al_truthy(xalProperListP(b)) && (xalProperListLen(b) === 2n)))) {
      return xalT9cRetBinds(tail(bs), seq, itv, ctv, ic, cc, iloc, cloc, iam, cam, tvmap, ctx);
    } else {
      const bv = head(b);
      const nm = xalT9cRawBinderSym(bv);
      const ann = xat9ExpandAnn(xalT9cRawParamAnn(bv), al_at(ctx, 9n), xat9Vars(mapKeys(tvmap), new Map()));
      const itvs = xalT9cTvsOf(nth(1n, b), ut, ul, ua, ctx);
      const iconc = (
        ((!(ann === null)) && (!(al_eq(ann, sym("any")))))
          ? (
            al_bool((!al_truthy(xalT9cDynamicAnnP(ann)))) &&
            al_bool((xalT9cAnnTvs(ann, tvmap, null) === null))
          )
          : ((itvs === null) ? xalT9cExprConcreteP(nth(1n, b), ut, uc, ul, ua, ctx) : null)
      );
      const isAm = al_or(
        ((!(ann === null)) ? xalT9cMapValAnyP(ann) : null),
        () => ((ann === null) ? xalT9cAnyMapP(nth(1n, b), ul, ua) : null)
      );
      const ntv = ((nm === null) ? ctv : ((itvs === null) ? mapDel(ctv, stringDowncase(al_str(nm))) : mapPut(ctv, stringDowncase(al_str(nm)), itvs)));
      const nc = ((nm === null) ? cc : (al_truthy(iconc) ? mapPut(cc, stringDowncase(al_str(nm)), true) : mapDel(cc, stringDowncase(al_str(nm)))));
      const nloc = ((nm === null) ? cloc : mapPut(cloc, stringDowncase(al_str(nm)), true));
      const nam = ((nm === null) ? cam : (al_truthy(isAm) ? mapPut(cam, stringDowncase(al_str(nm)), true) : mapDel(cam, stringDowncase(al_str(nm)))));
      return xalT9cRetBinds(tail(bs), seq, itv, ntv, ic, nc, iloc, nloc, iam, nam, tvmap, ctx);
    }
  }
}

/** Checks every expression in `es` at a TV-typed return position. */
// local
/** @param {unknown} es @param {unknown} rkind @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} cenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {ReadonlyMap<string, unknown>} tvmap @param {readonly unknown[]} ctx @param {string} gname @returns {[boolean, unknown]} */
function xalT9cCheckRetList(es, rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname) {
  if ((!pairp(es))) {
    return cons(true, true);
  } else {
    const r = xalT9cCheckRetTv(head(es), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname);
    if ((head(r) === null)) {
      return r;
    } else {
      return xalT9cCheckRetList(tail(es), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname);
    }
  }
}

/** Checks every `match` clause body result at a TV-typed return position. */
// local
/** @param {unknown} cls @param {readonly string[]} stags @param {unknown} rkind @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} cenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {ReadonlyMap<string, unknown>} tvmap @param {readonly unknown[]} ctx @param {string} gname @returns {[boolean, unknown]} */
function xalT9cCheckRetMatch(cls, stags, rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname) {
  if ((!pairp(cls))) {
    return cons(true, true);
  } else {
    const sp = xalSplitMatchClause(head(cls));
    if (((al_at(sp, 0n) === null) || al_eq(al_at(sp, 1n), sym("__xt18a_end")))) {
      return xalT9cCheckRetMatch(tail(cls), stags, rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname);
    } else {
      const ntv = xalT9cRawTagPat(al_at(sp, 1n), stags, tvenv);
      const nc = xalT9cRawPatDropB(al_at(sp, 1n), cenv);
      const nloc = xalT9cRawPatLocs(al_at(sp, 1n), locs);
      const nam = xalT9cRawPatDropB(al_at(sp, 1n), amaps);
      const r = xalT9cCheckRetTv(xalT9cRawLast(al_at(sp, 4n)), rkind, ntv, nc, nloc, nam, tvmap, ctx, gname);
      if ((head(r) === null)) {
        return r;
      } else {
        return xalT9cCheckRetMatch(tail(cls), stags, rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname);
      }
    }
  }
}

/**
 * Walks every result position of `e` when a constrained generic declares a TV-typed return (`rkind`),
 * rejecting concrete values (and `nil` at non-nullable returns) that cannot inhabit the caller type variable.
 */
// local
/** @param {unknown} e @param {unknown} rkind @param {ReadonlyMap<string, unknown>} tvenv @param {ReadonlyMap<string, boolean>} cenv @param {ReadonlyMap<string, boolean>} locs @param {ReadonlyMap<string, boolean>} amaps @param {ReadonlyMap<string, unknown>} tvmap @param {readonly unknown[]} ctx @param {string} gname @returns {[boolean, unknown]} */
function xalT9cCheckRetTv(e, rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname) {
  const err = cons(
    null,
    ("Trait error: concrete return value of generic " + gname + " does not match its declared type variable return type")
  );
  if ((e === null)) {
    if ((al_eq(rkind, sym("opt")) || al_eq(rkind, sym("list")))) {
      return cons(true, true);
    } else {
      return err;
    }
  } else if ((!(pairp(e) && al_truthy(xalProperListP(e)) && symbolp(head(e)) && (!(head(e) === null))))) {
    const etvs = xalT9cTvsOf(e, tvenv, locs, amaps, ctx);
    if (((etvs === null) && al_truthy(xalT9cExprConcreteP(e, tvenv, cenv, locs, amaps, ctx)))) {
      return err;
    } else {
      return cons(true, true);
    }
  } else {
    const hn = stringDowncase(al_str(head(e)));
    const n = xalProperListLen(e);
    if ((al_equal(hn, "list") && (n === 1n))) {
      if (al_eq(rkind, sym("list"))) {
        return cons(true, true);
      } else {
        return err;
      }
    } else if ((al_equal(hn, "vec") && (n === 1n))) {
      if (al_eq(rkind, sym("vec"))) {
        return cons(true, true);
      } else {
        return err;
      }
    } else if (((al_equal(hn, "progn") || al_equal(hn, "with-arena")) && pairp(tail(e)))) {
      return xalT9cCheckRetTv(xalT9cRawLast(tail(e)), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname);
    } else if ((al_equal(hn, "if") && (n === 4n))) {
      return xalT9cCheckRetList([nth(2n, e), nth(3n, e)], rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname);
    } else if ((al_equal(hn, "if") && (n === 3n))) {
      return xalT9cCheckRetList([nth(2n, e), null], rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname);
    } else if (((al_equal(hn, "when") || al_equal(hn, "unless")) && pairp(tail(e)))) {
      return xalT9cCheckRetList([xalT9cRawLast(tail(e)), null], rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname);
    } else if (al_equal(hn, "cond")) {
      return xalT9cCheckRetList(xalT9cCondResults(tail(e), null), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname);
    } else if ((al_equal(hn, "case") && (n >= 2n))) {
      return xalT9cCheckRetList(xalT9cCaseResults(tail(tail(e)), null), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname);
    } else if ((al_equal(hn, "match") && (n >= 2n))) {
      return xalT9cCheckRetMatch(tail(tail(e)), xalT9cTvsOf(head(tail(e)), tvenv, locs, amaps, ctx), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname);
    } else if (al_equal(hn, "or")) {
      if ((tail(e) === null)) {
        return xalT9cCheckRetTv(null, rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname);
      } else if ((tail(tail(e)) === null)) {
        return xalT9cCheckRetTv(head(tail(e)), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname);
      } else {
        const etvs = xalT9cTvsOf(e, tvenv, locs, amaps, ctx);
        if (((etvs === null) &&
          al_truthy(xalT9cExprConcreteP(xalT9cRawLast(tail(e)), tvenv, cenv, locs, amaps, ctx)))) {
          return err;
        } else {
          return cons(true, true);
        }
      }
    } else if ((al_equal(hn, "and") && pairp(tail(e)))) {
      return xalT9cCheckRetList(((n > 2n) ? [xalT9cRawLast(tail(e)), null] : tail(e)), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname);
    } else if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) &&
      (n >= 3n) &&
      al_truthy(xalProperListP(head(tail(e)))))) {
      const br = xalT9cRetBinds(head(tail(e)), al_equal(hn, "let*"), tvenv, tvenv, cenv, cenv, locs, locs, amaps, amaps, tvmap, ctx);
      return xalT9cCheckRetTv(xalT9cRawLast(tail(tail(e))), rkind, al_at(br, 0n), al_at(br, 1n), al_at(br, 2n), al_at(br, 3n), tvmap, ctx, gname);
    } else if (((al_equal(hn, "bind") || al_equal(hn, "mv-let")) &&
      (n >= 4n) &&
      al_truthy(xalProperListP(head(tail(e)))))) {
      const ps = head(tail(e));
      const prod = nth(2n, e);
      const vs = (
        (pairp(prod) && al_truthy(xalProperListP(prod)) && al_eq(head(prod), sym("values")))
          ? tail(prod)
          : null
      );
      const base = xalT9cRawDropPs(ps, tvenv);
      const ntv = (
        (vs === null)
          ? xalT9cTvsBindAll(ps, xalT9cTvsOf(prod, tvenv, locs, amaps, ctx), base)
          : xalT9cTvsBindVals(ps, vs, tvenv, base, locs, amaps, ctx)
      );
      return xalT9cCheckRetTv(xalT9cRawLast(tail(tail(tail(e)))), rkind, ntv, xalT9cRawDropPsB(ps, cenv), xalT9cRawAddLocs(ps, locs), xalT9cRawDropPsB(ps, amaps), tvmap, ctx, gname);
    } else {
      const etvs = xalT9cTvsOf(e, tvenv, locs, amaps, ctx);
      if (((etvs === null) && al_truthy(xalT9cExprConcreteP(e, tvenv, cenv, locs, amaps, ctx)))) {
        return err;
      } else {
        return cons(true, true);
      }
    }
  }
}

/** Skips leading contract clauses (`requires`/`ensures`/`decreases`) to locate body expression forms. */
// local
/** @param {unknown} es @returns {unknown} */
function xalT9cRawBodyExprs(es) {
  if ((!pairp(es))) {
    return null;
  } else if (al_truthy((() => {
    const h = xalT9cHead(head(es));
    return (al_equal(h, "requires") || (al_equal(h, "ensures") || al_equal(h, "decreases")));
  })())) {
    return xalT9cRawBodyExprs(tail(es));
  } else {
    return es;
  }
}

/**
 * Pre-substitution caller-TV flow and return-type audit of one constrained generic body: refuses caller-TV flows
 * through control/binder forms, typed relabels, direct lambdas, and concrete returns at TV-typed return positions.
 */
// local
/** @param {readonly unknown[]} g @param {ReadonlyMap<string, unknown>} tvmap @param {readonly unknown[]} cctx @returns {[boolean, unknown]} */
function xalT9cCheckGenericRaw(g, tvmap, cctx) {
  const tvenv = xalT9cRawParamTvenv(al_at(g, 4n), tvmap, new Map());
  const cenv = xalT9cRawParamCenv(al_at(g, 4n), tvmap, new Map());
  const locs = xalT9cRawAddLocs(al_at(g, 4n), new Map());
  const amaps = xalT9cRawParamAmaps(al_at(g, 4n), new Map());
  const sig = al_at(g, 5n);
  const hasRet = (pairp(sig) && (al_eq(head(sig), sym("->")) && pairp(tail(sig))));
  const rawRet = (al_truthy(hasRet) ? head(tail(sig)) : null);
  const bexprs = xalT9cRawBodyExprs(al_at(g, 6n));
  const blast = xalT9cRawLast(bexprs);
  const gname = stringDowncase(al_str(al_at(g, 1n)));
  const vars = xat9Vars(al_at(g, 2n), new Map());
  const esigs = mapPut(al_at(cctx, 9n), sym("__xat9_vars"), vars);
  const xctx = [esigs, vars];
  const xenv = xat9BindTypes(al_at(g, 4n), null, new Map(), esigs, vars);
  const shapeError = xat9Audit(gname, vars, al_at(g, 4n), bexprs, rawRet, al_at(cctx, 9n));
  const br = (
    al_truthy(shapeError)
      ? cons(null, shapeError)
      : xalT9cRawCheckItems(bexprs, tvenv, locs, amaps, xenv, xctx, tvmap, cctx)
  );
  if ((head(br) === null)) {
    return br;
  } else {
    const expRet = (al_truthy(hasRet) ? xat9ExpandAnn(rawRet, al_at(cctx, 9n), vars) : null);
    const retTvs = (al_truthy(hasRet) ? xalT9cAnnTvs(expRet, tvmap, null) : null);
    const btvs = ((blast === null) ? null : xalT9cTvsOf(blast, tvenv, locs, amaps, cctx));
    const rkind = (
      (al_truthy(hasRet) && (!(retTvs === null)) && (!al_truthy(xalT9cDynamicAnnP(expRet))))
        ? xalT9cRetTvKind(expRet, tvmap)
        : null
    );
    if (al_eq(expRet, sym("__xat9_budget_err"))) {
      return cons(null, "Type alias expansion size limit exceeded");
    } else if ((al_truthy(hasRet) &&
      (!al_truthy(xalT9cDynamicAnnP(expRet))) &&
      (!(blast === null)) &&
      (!(al_truthy(xalT9cStrSubsetP(btvs, retTvs)))) &&
      (!(al_truthy(xat9SlotOkP(expRet, blast, xenv, al_at(xctx, 0n))) &&
        (!(al_truthy(xalT9cFnSlotP(expRet)) && al_truthy(xat9TailLambdaP(blast)))))))) {
      return cons(
        null,
        ("Trait error: return value of generic " + gname + " of a caller type variable does not match its declared return type")
      );
    } else if (((!(rkind === null)) && pairp(bexprs))) {
      return xalT9cCheckRetTv(blast, rkind, tvenv, cenv, locs, amaps, tvmap, cctx, gname);
    } else {
      return cons(true, true);
    }
  }
}

/** Round 53/55/57 T9C negative extraction parity cases (kept in shard so `xal-st-t9c-extract-negs` stays under cap). */
// local
/** @returns {readonly string[]} */
function xalStT9cR55Negs() {
  const s = xalStT9cR16Sink();
  return [
    (s + "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if x 1 0))) (def (bad (b Sh)) ((x b)) -> i64 (cmp (fx= (car (list x)) 0) t)) (def top () -> i64 (bad 5))"),
    (s + "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if x 1 0))) (def (bad (b Sh)) ((x b)) -> i64 (cmp (< (car (list x)) 1) t)) (def top () -> i64 (bad 5))"),
    (s + "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 0)) (def (bad (b Sh)) ((x b)) -> i64 (cmp (cat (car (list x)) \"a\") \"a\")) (def top () -> i64 (bad 5))"),
    (s + "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (cmp (h (car (list x))) 0)) (def top () -> i64 (bad 5))"),
    (s + "(struct Box (v i64)) (def (bad (b Sh)) ((x b)) -> i64 (cmp (Box-v (make-Box (car (list x)))) 0)) (def top () -> i64 (bad 5))"),
    (s + "(struct Box (v i64)) (def (bad (b Sh)) ((x b) (bx Box)) -> i64 (cmp (Box-v (Box-with-v bx (car (list x)))) 0)) (def top ((bx Box)) -> i64 (bad 5 bx))"),
    (s + "(trait (Ord2 a) (cmp2 ((x a) (k i64)) -> i64)) (impl (Ord2 i64) (def cmp2 ((x i64) (k i64)) -> i64 k)) (def (bad (b Sh)) ((x b)) -> i64 (cmp2 1 x)) (def top () -> i64 (bad 5))"),
    (s + "(def (gk (a Ord)) ((x a) (k i64)) -> i64 (cmp x x)) (def (bad (b Sh)) ((x b)) -> i64 (gk 1 x)) (def top () -> i64 (bad 5))"),
    (s + "(def (bad (b Sh)) ((x b)) -> i64 x) (def top () -> i64 (bad 5))"),
    (s + "(def (bad (b Sh)) ((x b) (c bool)) -> i64 (if c x 0)) (def top () -> i64 (bad 5 t))"),
    (s + "(def (bad (b Sh)) ((x b) (c bool)) -> i64 (cond (c x) (t 0))) (def top () -> i64 (bad 5 t))"),
    (s + "(def (bad (b Sh)) ((x b) (k i64)) -> i64 (case k (1 x) (else 0))) (def top () -> i64 (bad 5 1))"),
    (s + "(def (bad (b Sh)) ((x b)) -> i64 (and t x)) (def top () -> i64 (bad 5))"),
    (s + "(def (bad (b Sh)) ((x b)) -> i64 (or nil x)) (def top () -> i64 (bad 5))"),
    (s + "(def (bad (b Sh)) ((x b) (c bool)) -> i64 (if c (progn x) 0)) (def top () -> i64 (bad 5 t))"),
    (s + "(def (bad (b Sh)) ((x b)) -> i64 ((lambda ((v i64)) v) x)) (def top () -> i64 (bad 5))"),
    (s + "(def (bad (b Sh)) ((x b)) -> i64 (bind ((u i64) (w i64)) (values x x) u)) (def top () -> i64 (bad 5))"),
    (s + "(def (bad (b Sh)) ((x b)) -> i64 (mv-let ((u i64) (w i64)) (values x x) u)) (def top () -> i64 (bad 5))"),
    (s + "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (or nil x))) (def top () -> i64 (bad 5))"),
    (s + "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (bind (u) (values x) (h u))) (def top () -> i64 (bad 5))"),
    (s + "(def h ((v i64)) -> i64 v) (data (Opt a) (Som (v a)) (Non)) (def (bad (b Sh)) ((x b)) -> i64 (match (Som x) ((Som y) (h y)) (Non 0))) (def top () -> i64 (bad 5))"),
    (s + "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (at (vec x) 0))) (def top () -> i64 (bad 5))"),
    (s + "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (nth 0 (list x)))) (def top () -> i64 (bad 5))"),
    (s + "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (cdr (cons 1 x)))) (def top () -> i64 (bad 5))"),
    (s + "(def (bad (b Sh)) ((x b)) -> b 0) (def top () -> i64 (bad 5))"),
    (s + "(def (bad (b Sh)) ((x b)) -> b (progn 0)) (def top () -> i64 (bad 5))"),
    (s + "(def (bad (b Sh)) ((x b)) -> b (fx+ 0 0)) (def top () -> i64 (bad 5))"),
    (s + "(def (bad (b Sh)) ((x b)) -> (list b) (list 0)) (def top () -> i64 (len (bad 5)))"),
    (s + "(def (bad (b Sh)) ((x b) (c bool)) -> b (if c x 0)) (def top () -> i64 (bad 5 t))"),
    (s + "(module mm (export h) (def h ((v i64)) -> i64 v)) (import mm) (def (bad (b Sh)) ((x b)) -> i64 (progn (mm/h x) 0)) (def top () -> i64 (bad 5))"),
    (s + "(module mm (export Pt make-Pt Pt-x) (struct Pt (x i64))) (import mm) (def (bad (b Sh)) ((x b)) -> i64 (progn (mm/make-Pt x) 0)) (def top () -> i64 (bad 5))"),
    (s + "(trait (Ord3 a) (cmp3 ((x a) (k (list any))) -> i64)) (impl (Ord3 i64) (def cmp3 ((x i64) (k (list any))) -> i64 0)) (def (bad (b Sh)) ((x b)) -> i64 (cmp3 1 (list x))) (def top () -> i64 (bad 5))"),
    (s + "(def hf ((f (fn () i64))) -> i64 0) (def (bad (b Sh)) ((x b) (c bool)) -> i64 (hf (if c (lambda () x) (lambda () 0)))) (def top () -> i64 (bad 5 t))"),
    (s + "(def (bad (b Sh)) ((x b) (c bool)) -> (fn () b) (lambda () (if c x 0))) (def top () -> i64 (progn (bad 5 t) 0))"),
    (s + "(def (bad (b Sh)) ((x b) (k i64)) -> b (case k (1 x))) (def top () -> i64 (bad 5 1))"),
    (s + "(def (bad (b Sh)) ((x b)) -> i64 (progn (list-head-or x 0) 0)) (def top () -> i64 (bad 5))"),
    (s + "(type (D0 a) (pair a a)) (type (D1 a) (D0 (D0 a))) (type (D2 a) (D1 (D1 a))) (type (D3 a) (D2 (D2 a))) (type (D4 a) (D3 (D3 a))) (type (D5 a) (D4 (D4 a))) (def (bad (b Sh)) ((x b) (y (D5 i64))) -> i64 0) (def top () -> i64 0)"),
    (s + "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((u any) x)) (h u))) (def top () -> i64 (bad 5))"),
    (s + "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((u (? any)) x)) (h u))) (def top () -> i64 (bad 5))"),
    (s + "(type AnyT any) (def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((u AnyT) x)) (h u))) (def top () -> i64 (bad 5))"),
    (s + "(def (bad (b Sh)) ((x b)) -> b (let (((u any) 0)) u)) (def top () -> i64 (bad 5))"),
    (s + "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hlf (list (lambda () x) (lambda () 0)))) (def top () -> i64 (bad 5))"),
    (s + "(def hvf ((fs (vec (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hvf (vec (lambda () x) (lambda () 0)))) (def top () -> i64 (bad 5))"),
    (s + "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hlf (reverse (list (lambda () x) (lambda () 0))))) (def top () -> i64 (bad 5))"),
    (s + "(def (dup a) ((v a)) -> (pair a a) (cons v v)) (def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup 1)))))))))))))))) (def top () -> i64 0)"),
    (s + "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (m (map str any))) -> i64 (hli (append (list x) (get m \"k\")))) (def top ((m (map str any))) -> i64 (bad 5 m))"),
    (s + "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (ys list)) -> i64 (hli (append (list x) ys))) (def top ((ys list)) -> i64 (bad 5 ys))"),
    (s + "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (m (map str any))) -> i64 (hli (append (list 0) (get m \"k\") (list x)))) (def top ((m (map str any))) -> i64 (bad 5 m))"),
    (s + "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (ws (list any))) -> i64 (hli (append (list x) ws))) (def top ((ws (list any))) -> i64 (bad 5 ws))"),
    (s + "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (tp (tuple i64 str))) -> i64 (hli (list x (vec-ref tp 0)))) (def top ((tp (tuple i64 str))) -> i64 (bad 5 tp))"),
    (s + "(def (bad (b Sh)) ((x b) (tp (tuple i64 str))) -> (list i64) (list x (vec-ref tp 0))) (def top ((tp (tuple i64 str))) -> i64 (len (bad 5 tp)))"),
    (s + "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b) (tp (tuple (fn () i64) str))) -> i64 (hlf (list (lambda () x) (vec-ref tp 0)))) (def top ((tp (tuple (fn () i64) str))) -> i64 (bad 5 tp))"),
    (s + "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (pl (pair i64 (list i64)))) -> i64 (hli (list x (nth 1 pl)))) (def top ((pl (pair i64 (list i64)))) -> i64 (bad 5 pl))"),
    (s + "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hli (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (list x) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)))) (def top () -> i64 (bad 5))"),
    (s + "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((tp (tuple b i64)) (vec x 0))) (h (vec-get-or tp 0 0)))) (def top () -> i64 (bad 5))"),
    (s + "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((tp (tuple b i64)) (vec x 0))) (h (vec-get-or tp -2 \"s\")))) (def top () -> i64 (bad 5))"),
    (s + "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hli (cons ((lambda (z) z) x) (list 0)))) (def top () -> i64 (bad 5))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b) (m (map str i64))) -> i64 (hm (put m \"k\" ((lambda (z) z) x)))) (def top ((m (map str i64))) -> i64 (bad 5 m))"),
    (s + "(def (bad (b Sh)) ((x b)) -> (list i64) (append (list 0) (list ((lambda (z) z) x)))) (def top () -> i64 (len (bad 5)))"),
    (s + "(def hv ((v (vec i64))) -> i64 0) (def (bad (b Sh)) ((x b) (v (vec i64))) -> i64 (hv (vec-set v 0 ((lambda (z) z) x)))) (def top ((v (vec i64))) -> i64 (bad 5 v))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (put m \"k\" x))) (hm m))) (def top () -> i64 (bad 5))"),
    (s + "(def (pk a) ((m (map str a)) (v a)) -> (map str a) (put m \"k\" v)) (def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (pk m x) (hm m)))) (def top () -> i64 (bad 5))"),
    (s + "(def hvf ((fs (vec (fn (i64) i64)))) -> i64 0) (def (bad (b Sh)) ((x b) d) -> i64 (let (((v (vec (fn (b) i64))) (vec (lambda ((q b)) 0)))) (hvf (vec-set v 0 d)))) (def top () -> i64 (bad 5 0))"),
    (s + "(def hmf ((m (map str (fn (i64) i64)))) -> i64 0) (def (bad (b Sh)) ((x b) d) -> i64 (let (((m (map str (fn (b) i64))) (put (map) \"a\" (lambda ((q b)) 0)))) (hmf (put m \"k\" d)))) (def top () -> i64 (bad 5 0))"),
    (s + "(def hf ((f (fn (i64) i64))) -> i64 0) (def (bad (b Sh)) ((x b) d) -> i64 (let (((tp (tuple (fn (b) i64) i64)) (vec (lambda ((q b)) 0) 0))) (hf (vec-get-or tp 0 d)))) (def top () -> i64 (bad 5 0))"),
    (s + "(def hf ((f (fn (i64) i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let (((tp (tuple (fn (b) i64) i64)) (vec (lambda ((q b)) 0) 0))) (hf (vec-get-or tp 0 (lambda (q) q))))) (def top () -> i64 (bad 5))"),
    (s + "(def (g (b Sh)) ((x b) (xs (list i64))) -> i64 (let ((y (car xs))) (if (functionp y) 1 0))) (def top ((xs (list i64))) -> i64 (g 5 xs))"),
    (s + "(def (g (b Sh)) ((x b) (xs (list i64))) -> i64 (let (((y i64) (car xs))) (if (functionp y) 1 0))) (def top ((xs (list i64))) -> i64 (g 5 xs))"),
    (s + "(def (g (b Sh)) ((x b) (xs (list i64))) -> i64 (let ((x (car xs))) (if (functionp x) 1 0))) (def top ((xs (list i64))) -> i64 (g 5 xs))"),
    (s + "(impl (Sh bool) (def shw ((x bool)) -> i64 (if x 1 0))) (def (g (b Sh)) ((x b)) -> bool (functionp x)) (def top () -> i64 (if (g t) 1 0))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (let ((m2 (put m \"k\" x))) (hm m)))) (def top () -> i64 (bad 5))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (let ((f (lambda () (put m \"k\" x)))) (hm m)))) (def top () -> i64 (bad 5))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (hm m) (put m \"k\" x) 0)) (def top () -> i64 (bad 5))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (if t (put m \"k\" x) m))) (hm m))) (def top () -> i64 (bad 5))"),
    (s + "(data (D a) (functionp (v a)) (Nn)) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
    (s + "(def (functionp a) ((v a)) -> bool t) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
    (s + "(def- (functionp a) ((v a)) -> bool t) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
    (s + "(defun-local (functionp a) ((v a)) -> bool t) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
    (s + "(data (D a) (functionp (v a)) (Nn)) (def (g (b Sh)) ((x b) (n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (g 5 3))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (if (null x) m m))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (if (null x) m (map)))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (or m m))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (cond ((null x) m) (t m)))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (vv (vec m))) (let (((mb (map str b)) (vec-ref vv 0))) (hm m)))) (def top () -> i64 (bad 5))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (ll (list m))) (progn (pk (car ll) x) (hm m)))) (def top () -> i64 (bad 5))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (vv (vec m))) (progn (pk (vec-get-or vv 0 m) x) (hm m)))) (def top () -> i64 (bad 5))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (struct (Bx a) (v a)) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (bx (make-Bx m))) (progn (pk (Bx-v bx) x) (hm m)))) (def top () -> i64 (bad 5))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (data (Op a) (Sm (v a)) (Nn)) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (o (Sm m))) (progn (match o ((Sm mm) (pk mm x)) (Nn 0)) (hm m)))) (def top () -> i64 (bad 5))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (if (null x) (map) (map)))) (progn (pk m x) (hm m)))) (def top () -> i64 (bad 5))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (or nil (map)))) (progn (pk m x) (hm m)))) (def top () -> i64 (bad 5))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (vec (hm m) (put m \"k\" x)) 0))) (def top () -> i64 (bad 5))")
  ];
}

/** Round 53/55/57/63/65/67 T9C positive extraction parity controls: gradual joins, map get, narrowing, T12 refinements. */
// local
/** @returns {readonly string[]} */
function xalStT9cR55Poss() {
  const s = xalStT9cR16Sink();
  return [
    (s + "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if x 1 0))) (def (good (b Sh)) ((xs (list b))) -> i64 (cmp (null xs) nil)) (def top ((w (list i64))) -> i64 (good w))"),
    (s + "(def (gk (a Ord)) ((x a) (k (list any))) -> i64 (cmp x x)) (def (good (b Sh)) ((x b)) -> i64 (gk 1 (list x))) (def top () -> i64 (good 5))"),
    (s + "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (get (put (map) \"k\" x) \"k\"))) (def top () -> i64 (good 5))"),
    (s + "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b) (c bool)) -> i64 (h (cond (c x) (t 0)))) (def top () -> i64 (good 5 t))"),
    (s + "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (or x 0))) (def top () -> i64 (good 5))"),
    (s + "(def ap ((f (fn () any))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (ap (lambda () x))) (def top () -> i64 (good 5))"),
    (s + "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b) (c bool)) -> i64 (let ((f (if c (lambda () x) (lambda () 0)))) (hf f))) (def top () -> i64 (good 5 t))"),
    (s + "(def (good (b Sh)) ((x b) (c bool)) -> b (let (((u (or b str)) (if c x \"s\"))) (if (stringp u) x u))) (def top () -> i64 (good 5 t))"),
    (s + "(def (good (b Sh)) ((x b) (a any)) -> b (if a x a)) (def top () -> i64 (good 5 1))"),
    (s + "(def (good (b Sh)) ((m (map str b))) -> i64 (get m \"k\")) (def top ((m (map str i64))) -> i64 (good m))"),
    (s + "(type Pz (i64 b (> b 0))) (def h ((v Pz)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h 1)) (def top () -> i64 (good 5))"),
    (s + "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b) (c bool)) -> i64 (let (((u any) (if c x 0))) (h u))) (def top () -> i64 (good 5 t))"),
    (s + "(def hli ((xs (list i64))) -> i64 0) (def (good (b Sh)) ((x b) (m (map str (list i64)))) -> i64 (hli (append (get m \"k\") (list x)))) (def top ((m (map str (list i64)))) -> i64 (good 5 m))"),
    (s + "(trait (Ap a) (apf ((x a) (f (fn () i64))) -> i64)) (impl (Ap i64) (def apf ((x i64) (f (fn () i64))) -> i64 0)) (def (good (b Sh) (c2 Ap)) ((x b) (y c2) (c bool)) -> i64 (apf y (if c (lambda () x) (lambda () 0)))) (def top () -> i64 (good 5 1 t))"),
    (s + "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (lambda () -> any x))) (def top () -> i64 (good 5))"),
    (s + "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (car (list (lambda () x) (lambda () 0))))) (def top () -> i64 (good 5))"),
    (s + "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (cadr (list (lambda () 0) (lambda () x))))) (def top () -> i64 (good 5))"),
    (s + "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (nth 1 (list (lambda () 0) (lambda () x))))) (def top () -> i64 (good 5))"),
    (s + "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (at (vec (lambda () 0) (lambda () x)) 1))) (def top () -> i64 (good 5))"),
    (s + "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hlf (cdr (list (lambda () 0) (lambda () x))))) (def top () -> i64 (good 5))"),
    (s + "(def hli ((xs (list i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hli (list x (mod 5 2)))) (def top () -> i64 (good 5))"),
    (s + "(def hli ((xs (list i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hli (list x 9223372036854775807))) (def top () -> i64 (good 5))"),
    (s + "(def hm ((m (map str any))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hm (put (put (map) \"k\" x) \"j\" 0))) (def top () -> i64 (good 5))"),
    (s + "(def hf ((f (fn () (list i64)))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (lambda () -> (list any) (list x)))) (def top () -> i64 (good 5))"),
    (s + "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b) (m (map str any))) -> i64 (hf (car (append (list (lambda () x)) (get m \"k\"))))) (def top ((m (map str any))) -> i64 (good 5 m))"),
    (s + "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (let (((tp (tuple b i64)) (vec x 0))) (h (vec-get-or tp 1 0)))) (def top () -> i64 (good 5))"),
    (s + "(data (Op a) (Sm a) (Nn)) (def ho ((o (Op any))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (ho (Sm x))) (def top () -> i64 (good 5))"),
    (s + "(data (Op a) (Sm a) (Nn)) (def ho ((o (Op i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (ho (Sm x))) (def top () -> i64 (good 5))"),
    (s + "(struct (Box a) (v a)) (def (good (b Sh)) ((x b)) -> (Box any) (make-Box x)) (def top () -> i64 (progn (good 5) 0))"),
    (s + "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (car (cdr (list x 0))))) (def top () -> i64 (good 5))"),
    (s + "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (vec-ref (vec-set (vec x 0) 1 0) 0))) (def top () -> i64 (good 5))"),
    (s + "(def hlf ((fs (list (fn (i64) i64)))) -> i64 0) (def (good (b Sh)) ((x b) d) -> i64 (let (((l (list (fn (b) i64))) (list (lambda ((q b)) 0)))) (hlf (append (list d) l)))) (def top () -> i64 (good 5 0))"),
    (s + "(def hmf ((m (map str (fn (i64) i64)))) -> i64 0) (def (good (b Sh)) ((x b) d) -> i64 (let* ((m (map)) (m2 (put m \"b\" d)) (m3 (put m2 \"a\" (lambda ((q b)) 0)))) (hmf m3))) (def top () -> i64 (good 5 0))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (let ((m (map))) (put m \"k\" x) (hm m))) (def top () -> i64 (good 5))"),
    (s + "(impl (Sh str) (def shw ((x str)) -> i64 2)) (def (good (b Sh)) ((x b)) -> bool (functionp x)) (def top () -> i64 (if (good \"a\") 1 0))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (vec (put m \"k\" x) (hm m)) 0))) (def top () -> i64 (good 5))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (list (put m \"k\" x) (hm m)) 0))) (def top () -> i64 (good 5))"),
    (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (idm a) ((m (map str a))) -> (map str a) m) (def (good (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (idm m))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (good 5))"),
    (s + "(data (D a) (functionp (v a)) (Nn)) (def h ((n i64)) -> i64 (if (functionp n) 1 0)) (def top () -> i64 (h 3))")
  ];
}

